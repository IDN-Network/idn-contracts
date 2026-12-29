const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("RateLimiter", function () {
  async function deploy() {
    const [owner] = await ethers.getSigners();
    const limiter = await ethers.deployContract("RateLimiterMock", [owner.address]);
    return { limiter, owner };
  }

  it("is unrestricted until a limit is set", async function () {
    const { limiter } = await deploy();
    await limiter.consume(ethers.parseEther("100"));
    expect(await limiter.remainingQuota()).to.equal(ethers.MaxUint256);
  });

  it("enforces the window quota and resets after the window", async function () {
    const { limiter, owner } = await deploy();
    await limiter.connect(owner).setLimit(100, 60);

    await limiter.consume(40);
    expect(await limiter.remainingQuota()).to.equal(60);
    await expect(limiter.consume(61))
      .to.be.revertedWithCustomError(limiter, "RateLimitExceeded");

    await ethers.provider.send("evm_increaseTime", [61]);
    await ethers.provider.send("evm_mine");
    expect(await limiter.remainingQuota()).to.equal(100);
    await limiter.consume(100);
    expect(await limiter.remainingQuota()).to.equal(0);
  });

  it("rejects a positive limit with a zero window", async function () {
    const { limiter, owner } = await deploy();
    await expect(limiter.connect(owner).setLimit(1, 0))
      .to.be.revertedWithCustomError(limiter, "InvalidRateWindow");
  });
});
