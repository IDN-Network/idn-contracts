const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("TokenBridge", function () {
  const SUPPLY = ethers.parseEther("1000");

  async function deploy(threshold = 2) {
    const [owner, user, r1, r2, r3, outsider] = await ethers.getSigners();
    const token = await ethers.deployContract("IDNToken", [owner.address, SUPPLY, SUPPLY]);
    const bridge = await ethers.deployContract("TokenBridge", [
      owner.address,
      await token.getAddress(),
      threshold,
    ]);
    const bridgeAddr = await bridge.getAddress();

    // Fund the user and the vault-related flows.
    await token.transfer(user.address, ethers.parseEther("100"));
    await bridge.addRelayer(r1.address);
    await bridge.addRelayer(r2.address);
    await bridge.addRelayer(r3.address);
    return { token, bridge, bridgeAddr, owner, user, r1, r2, r3, outsider };
  }

  it("rejects a zero threshold at deployment", async function () {
    const [owner] = await ethers.getSigners();
    const token = await ethers.deployContract("IDNToken", [owner.address, SUPPLY, 0]);
    const factory = await ethers.getContractFactory("TokenBridge");
    await expect(factory.deploy(owner.address, await token.getAddress(), 0))
      .to.be.revertedWithCustomError(factory, "InvalidThreshold");
  });

  it("locks tokens on deposit and emits an incrementing nonce", async function () {
    const { token, bridge, bridgeAddr, user } = await deploy();
    const amount = ethers.parseEther("10");
    await token.connect(user).approve(bridgeAddr, amount);

    await expect(bridge.connect(user).deposit(user.address, amount))
      .to.emit(bridge, "Deposit")
      .withArgs(0, user.address, user.address, amount);
    expect(await bridge.lockedBalance()).to.equal(amount);

    expect(await token.balanceOf(bridgeAddr)).to.equal(amount);
    expect(await bridge.depositNonce()).to.equal(1n);
  });

  it("rejects deposits of zero amount or to the zero address", async function () {
    const { bridge, user } = await deploy();
    await expect(bridge.connect(user).deposit(user.address, 0))
      .to.be.revertedWithCustomError(bridge, "ZeroAmount");
    await expect(bridge.connect(user).deposit(ethers.ZeroAddress, 1n))
      .to.be.revertedWithCustomError(bridge, "ZeroAddress");
  });

  it("releases only after the threshold of distinct relayers attests", async function () {
    const { token, bridge, bridgeAddr, owner, user, r1, r2 } = await deploy(2);
    // Seed the vault so there is something to release.
    await token.connect(user).approve(bridgeAddr, ethers.parseEther("50"));
    await bridge.connect(user).deposit(user.address, ethers.parseEther("50"));

    const amount = ethers.parseEther("5");
    const recipient = owner.address;
    const before = await token.balanceOf(recipient);

    await bridge.connect(r1).attest(recipient, amount, 7);
    expect(await token.balanceOf(recipient)).to.equal(before);

    await expect(bridge.connect(r2).attest(recipient, amount, 7))
      .to.emit(bridge, "Released");
    expect(await token.balanceOf(recipient)).to.equal(before + amount);
  });

  it("prevents a relayer from attesting twice for the same withdrawal", async function () {
    const { bridge, owner, r1 } = await deploy(2);
    await bridge.connect(r1).attest(owner.address, 1n, 1);
    await expect(bridge.connect(r1).attest(owner.address, 1n, 1))
      .to.be.revertedWithCustomError(bridge, "AlreadyAttested");
  });

  it("prevents replaying a processed withdrawal", async function () {
    const { token, bridge, bridgeAddr, owner, user, r1, r2, r3 } = await deploy(2);
    await token.connect(user).approve(bridgeAddr, ethers.parseEther("50"));
    await bridge.connect(user).deposit(user.address, ethers.parseEther("50"));

    await bridge.connect(r1).attest(owner.address, 1n, 42);
    await bridge.connect(r2).attest(owner.address, 1n, 42);

    await expect(bridge.connect(r3).attest(owner.address, 1n, 42))
      .to.be.revertedWithCustomError(bridge, "AlreadyProcessed");
  });

  it("rejects attestations from non-relayers", async function () {
    const { bridge, owner, outsider } = await deploy();
    await expect(bridge.connect(outsider).attest(owner.address, 1n, 1))
      .to.be.revertedWithCustomError(bridge, "NotRelayer");
  });

  it("binds withdrawal ids to chain and nonce", async function () {
    const { bridge, owner } = await deploy();
    const id1 = await bridge.withdrawalId(owner.address, 1n, 1);
    const id2 = await bridge.withdrawalId(owner.address, 1n, 2);
    expect(id1).to.not.equal(id2);
  });

  it("prevents removing a relayer below the threshold", async function () {
    const { bridge, r1, r2, r3 } = await deploy(3);
    await expect(bridge.removeRelayer(r1.address))
      .to.be.revertedWithCustomError(bridge, "InvalidThreshold");
    expect(await bridge.isRelayer(r1.address)).to.equal(true);
    expect(await bridge.isRelayer(r2.address)).to.equal(true);
    expect(await bridge.isRelayer(r3.address)).to.equal(true);
  });

  it("allows the owner to adjust the threshold within bounds", async function () {
    const { bridge } = await deploy(2);
    await bridge.setThreshold(3);
    expect(await bridge.threshold()).to.equal(3n);
    await expect(bridge.setThreshold(4))
      .to.be.revertedWithCustomError(bridge, "InvalidThreshold");
  });

  it("restricts relayer management to the owner", async function () {
    const { bridge, outsider } = await deploy();
    await expect(bridge.connect(outsider).addRelayer(outsider.address))
      .to.be.revertedWithCustomError(bridge, "NotOwner");
  });

  it("blocks deposits and attestations while paused", async function () {
    const { token, bridge, bridgeAddr, owner, user, r1 } = await deploy();
    await token.connect(user).approve(bridgeAddr, ethers.parseEther("10"));
    await bridge.pause();
    await expect(bridge.connect(user).deposit(user.address, ethers.parseEther("1")))
      .to.be.revertedWithCustomError(bridge, "EnforcedPause");
    await expect(bridge.connect(r1).attest(owner.address, 1n, 1))
      .to.be.revertedWithCustomError(bridge, "EnforcedPause");
    await bridge.unpause();
    await bridge.connect(user).deposit(user.address, ethers.parseEther("1"));
    expect(await token.balanceOf(bridgeAddr)).to.equal(ethers.parseEther("1"));
  });
});
