const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("MultiSigWallet", function () {
  async function deploy(required = 2) {
    const [a, b, c, d, outsider] = await ethers.getSigners();
    const owners = [a.address, b.address, c.address];
    const wallet = await ethers.deployContract("MultiSigWallet", [owners, required]);
    const target = await ethers.deployContract("CallTarget");
    return { wallet, target, a, b, c, d, outsider };
  }

  it("validates constructor arguments", async function () {
    const [a, b] = await ethers.getSigners();
    const factory = await ethers.getContractFactory("MultiSigWallet");
    await expect(factory.deploy([], 1)).to.be.revertedWithCustomError(factory, "InvalidOwners");
    await expect(factory.deploy([a.address, b.address], 3))
      .to.be.revertedWithCustomError(factory, "InvalidRequired");
    await expect(factory.deploy([a.address, a.address], 1))
      .to.be.revertedWithCustomError(factory, "InvalidOwners");
  });

  it("records owners and threshold", async function () {
    const { wallet, a, b, c } = await deploy(2);
    expect(await wallet.required()).to.equal(2n);
    expect(await wallet.getOwners()).to.deep.equal([a.address, b.address, c.address]);
    expect(await wallet.isOwner(a.address)).to.equal(true);
  });

  it("accepts ETH deposits", async function () {
    const { wallet, a } = await deploy();
    await a.sendTransaction({ to: await wallet.getAddress(), value: ethers.parseEther("1") });
    expect(await ethers.provider.getBalance(await wallet.getAddress()))
      .to.equal(ethers.parseEther("1"));
  });

  it("returns a submitted transaction by id", async function () {
    const { wallet, target, a } = await deploy();
    await wallet.connect(a).submit(await target.getAddress(), 0, "0x");
    const tx = await wallet.getTransaction(0);
    expect(tx.to).to.equal(await target.getAddress());
    expect(tx.executed).to.equal(false);
    expect(tx.numConfirmations).to.equal(1n);
  });

  it("submits with an automatic confirmation from the submitter", async function () {
    const { wallet, target, a } = await deploy();
    await wallet.connect(a).submit(await target.getAddress(), 0, "0x");
    expect(await wallet.getTransactionCount()).to.equal(1n);
    expect(await wallet.isConfirmed(0, a.address)).to.equal(true);
  });

  it("executes only after reaching the required confirmations", async function () {
    const { wallet, target, a, b } = await deploy(2);
    const data = target.interface.encodeFunctionData("increment");
    await wallet.connect(a).submit(await target.getAddress(), 0, data);

    await expect(wallet.connect(a).execute(0))
      .to.be.revertedWithCustomError(wallet, "NotEnoughConfirmations");

    await wallet.connect(b).confirm(0);
    await wallet.connect(a).execute(0);
    expect(await target.counter()).to.equal(1n);
    const tx = await wallet.transactions(0);
    expect(tx.executed).to.equal(true);
  });

  it("forwards ETH value when executing", async function () {
    const { wallet, target, a, b } = await deploy(2);
    await a.sendTransaction({ to: await wallet.getAddress(), value: ethers.parseEther("2") });
    const data = target.interface.encodeFunctionData("increment");
    await wallet.connect(a).submit(await target.getAddress(), ethers.parseEther("1"), data);
    await wallet.connect(b).confirm(0);
    await wallet.connect(b).execute(0);
    expect(await ethers.provider.getBalance(await target.getAddress()))
      .to.equal(ethers.parseEther("1"));
  });

  it("prevents double confirmation and double execution", async function () {
    const { wallet, target, a, b } = await deploy(2);
    const data = target.interface.encodeFunctionData("increment");
    await wallet.connect(a).submit(await target.getAddress(), 0, data);
    await expect(wallet.connect(a).confirm(0))
      .to.be.revertedWithCustomError(wallet, "TxAlreadyConfirmed");
    await wallet.connect(b).confirm(0);
    await wallet.connect(b).execute(0);
    await expect(wallet.connect(b).execute(0))
      .to.be.revertedWithCustomError(wallet, "TxAlreadyExecuted");
  });

  it("allows revoking a confirmation before execution", async function () {
    const { wallet, target, a, b } = await deploy(2);
    await wallet.connect(a).submit(await target.getAddress(), 0, "0x");
    await wallet.connect(b).confirm(0);
    await wallet.connect(b).revoke(0);
    await expect(wallet.connect(a).execute(0))
      .to.be.revertedWithCustomError(wallet, "NotEnoughConfirmations");
  });

  it("rejects non-owners", async function () {
    const { wallet, target, outsider } = await deploy();
    await expect(wallet.connect(outsider).submit(await target.getAddress(), 0, "0x"))
      .to.be.revertedWithCustomError(wallet, "NotOwner");
  });

  it("reverts the whole execution, leaving the tx pending, if the inner call fails", async function () {
    const { wallet, target, a, b } = await deploy(2);
    const data = target.interface.encodeFunctionData("fail");
    await wallet.connect(a).submit(await target.getAddress(), 0, data);
    await wallet.connect(b).confirm(0);
    await expect(wallet.connect(b).execute(0))
      .to.be.revertedWithCustomError(wallet, "ExecutionFailed");
  });
});
