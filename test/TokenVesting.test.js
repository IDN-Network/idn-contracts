const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("TokenVesting", function () {
  const SUPPLY = ethers.parseEther("1000");

  async function deploy({ cliff = 100, duration = 400 } = {}) {
    const [owner, beneficiary, outsider] = await ethers.getSigners();
    const token = await ethers.deployContract("IDNToken", [owner.address, SUPPLY, SUPPLY]);
    const latest = await ethers.provider.getBlock("latest");
    const start = latest.timestamp;
    const vesting = await ethers.deployContract("TokenVesting", [
      owner.address,
      await token.getAddress(),
      beneficiary.address,
      start,
      cliff,
      duration,
    ]);
    await token.transfer(await vesting.getAddress(), SUPPLY);
    return { token, vesting, owner, beneficiary, outsider, start };
  }

  it("releases nothing before the cliff", async function () {
    const { vesting } = await deploy();
    expect(await vesting.releasable()).to.equal(0);
    await expect(vesting.release()).to.be.revertedWithCustomError(vesting, "NothingToRelease");
  });

  it("releases a linear share after the cliff and the full amount at the end", async function () {
    const { token, vesting, beneficiary } = await deploy();

    await ethers.provider.send("evm_increaseTime", [200]);
    await ethers.provider.send("evm_mine");

    const mid = await vesting.releasable();
    expect(mid).to.be.gt(0);
    expect(mid).to.be.lt(SUPPLY);
    await vesting.release();
    const afterCliff = await token.balanceOf(beneficiary.address);
    expect(afterCliff).to.be.gte(mid);
    expect(afterCliff).to.be.lt(SUPPLY);

    await ethers.provider.send("evm_increaseTime", [400]);
    await ethers.provider.send("evm_mine");
    await vesting.release();
    expect(await token.balanceOf(beneficiary.address)).to.equal(SUPPLY);
    expect(await vesting.released()).to.equal(SUPPLY);
  });

  it("rejects an invalid schedule", async function () {
    const [owner, beneficiary] = await ethers.getSigners();
    const token = await ethers.deployContract("IDNToken", [owner.address, SUPPLY, 0]);
    const factory = await ethers.getContractFactory("TokenVesting");
    await expect(
      factory.deploy(owner.address, await token.getAddress(), beneficiary.address, 1, 10, 5)
    ).to.be.revertedWithCustomError(factory, "InvalidSchedule");
  });
});
