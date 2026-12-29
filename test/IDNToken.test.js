const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("IDNToken", function () {
  const CAP = ethers.parseEther("1000000");
  const INITIAL = ethers.parseEther("100");

  async function deploy() {
    const [owner, alice, bob] = await ethers.getSigners();
    const token = await ethers.deployContract("IDNToken", [owner.address, CAP, INITIAL]);
    return { token, owner, alice, bob };
  }

  it("has correct metadata and initial supply", async function () {
    const { token, owner } = await deploy();
    expect(await token.name()).to.equal("IDN Token");
    expect(await token.symbol()).to.equal("IDN");
    expect(await token.decimals()).to.equal(18);
    expect(await token.cap()).to.equal(CAP);
    expect(await token.totalSupply()).to.equal(INITIAL);
    expect(await token.balanceOf(owner.address)).to.equal(INITIAL);
  });

  it("transfers tokens between accounts", async function () {
    const { token, owner, alice } = await deploy();
    await token.transfer(alice.address, ethers.parseEther("10"));
    expect(await token.balanceOf(alice.address)).to.equal(ethers.parseEther("10"));
    expect(await token.balanceOf(owner.address)).to.equal(INITIAL - ethers.parseEther("10"));
  });

  it("reverts on transfer exceeding balance", async function () {
    const { token, alice, bob } = await deploy();
    await expect(token.connect(alice).transfer(bob.address, 1n))
      .to.be.revertedWithCustomError(token, "InsufficientBalance");
  });

  it("reverts on transfer to the zero address", async function () {
    const { token } = await deploy();
    await expect(token.transfer(ethers.ZeroAddress, 1n))
      .to.be.revertedWithCustomError(token, "ZeroAddress");
  });

  it("supports approve and transferFrom with allowance decrement", async function () {
    const { token, owner, alice, bob } = await deploy();
    await token.approve(alice.address, 50n);
    await token.connect(alice).transferFrom(owner.address, bob.address, 20n);
    expect(await token.allowance(owner.address, alice.address)).to.equal(30n);
    expect(await token.balanceOf(bob.address)).to.equal(20n);
  });

  it("reverts transferFrom above allowance", async function () {
    const { token, owner, alice, bob } = await deploy();
    await token.approve(alice.address, 5n);
    await expect(token.connect(alice).transferFrom(owner.address, bob.address, 6n))
      .to.be.revertedWithCustomError(token, "InsufficientAllowance");
  });

  it("treats max allowance as infinite", async function () {
    const { token, owner, alice, bob } = await deploy();
    await token.approve(alice.address, ethers.MaxUint256);
    await token.connect(alice).transferFrom(owner.address, bob.address, 1n);
    expect(await token.allowance(owner.address, alice.address)).to.equal(ethers.MaxUint256);
  });

  it("lets only the owner mint, and enforces the cap", async function () {
    const { token, alice, bob } = await deploy();
    await expect(token.connect(alice).mint(bob.address, 1n))
      .to.be.revertedWithCustomError(token, "NotOwner");

    await token.mint(bob.address, ethers.parseEther("5"));
    expect(await token.balanceOf(bob.address)).to.equal(ethers.parseEther("5"));

    await expect(token.mint(bob.address, CAP))
      .to.be.revertedWithCustomError(token, "CapExceeded");
  });

  it("burns from the caller's balance and reduces total supply", async function () {
    const { token, owner } = await deploy();
    await token.burn(ethers.parseEther("10"));
    expect(await token.balanceOf(owner.address)).to.equal(INITIAL - ethers.parseEther("10"));
    expect(await token.totalSupply()).to.equal(INITIAL - ethers.parseEther("10"));
  });

  it("reverts when burning more than the balance", async function () {
    const { token, alice } = await deploy();
    await expect(token.connect(alice).burn(1n))
      .to.be.revertedWithCustomError(token, "InsufficientBalance");
  });

  it("increases and decreases allowance", async function () {
    const { token, owner, alice } = await deploy();
    await token.increaseAllowance(alice.address, 40n);
    expect(await token.allowance(owner.address, alice.address)).to.equal(40n);
    await token.decreaseAllowance(alice.address, 15n);
    expect(await token.allowance(owner.address, alice.address)).to.equal(25n);
    await expect(token.decreaseAllowance(alice.address, 30n))
      .to.be.revertedWithCustomError(token, "InsufficientAllowance");
  });

  it("allows ownership transfer", async function () {
    const { token, owner, alice } = await deploy();
    await token.transferOwnership(alice.address);
    expect(await token.owner()).to.equal(alice.address);
    await expect(token.connect(owner).mint(owner.address, 1n))
      .to.be.revertedWithCustomError(token, "NotOwner");
  });
});
