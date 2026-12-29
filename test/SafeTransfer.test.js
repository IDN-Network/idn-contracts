const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("SafeTransfer", function () {
  it("moves a standard ERC-20 through transfer and transferFrom", async function () {
    const [owner, alice] = await ethers.getSigners();
    const token = await ethers.deployContract("IDNToken", [
      owner.address,
      ethers.parseEther("1000"),
      ethers.parseEther("100"),
    ]);
    const caller = await ethers.deployContract("SafeTransferCaller");
    const tokenAddr = await token.getAddress();
    const callerAddr = await caller.getAddress();

    await token.transfer(callerAddr, ethers.parseEther("10"));
    await caller.transfer(tokenAddr, alice.address, ethers.parseEther("4"));
    expect(await token.balanceOf(alice.address)).to.equal(ethers.parseEther("4"));

    await token.approve(callerAddr, ethers.parseEther("6"));
    await caller.transferFrom(tokenAddr, owner.address, alice.address, ethers.parseEther("6"));
    expect(await token.balanceOf(alice.address)).to.equal(ethers.parseEther("10"));
  });

  it("accepts a token that returns no value", async function () {
    const [owner, alice] = await ethers.getSigners();
    const token = await ethers.deployContract("NoReturnToken", [1000]);
    const caller = await ethers.deployContract("SafeTransferCaller");
    await token.transfer(await caller.getAddress(), 50);
    await caller.transfer(await token.getAddress(), alice.address, 20);
    expect(await token.balanceOf(alice.address)).to.equal(20);
    expect(await token.balanceOf(owner.address)).to.equal(950);
  });

  it("reverts when the target is not a contract", async function () {
    const [, alice] = await ethers.getSigners();
    const caller = await ethers.deployContract("SafeTransferCaller");
    await expect(caller.transfer(alice.address, alice.address, 1))
      .to.be.revertedWithCustomError(caller, "TransferFailed");
  });
});
