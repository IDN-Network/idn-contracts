const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("Timelock", function () {
  const DELAY = 60;

  async function deploy() {
    const [owner, outsider] = await ethers.getSigners();
    const timelock = await ethers.deployContract("Timelock", [owner.address, DELAY]);
    const target = await ethers.deployContract("CallTarget");
    return { timelock, target, owner, outsider };
  }

  it("rejects a zero delay", async function () {
    const [owner] = await ethers.getSigners();
    const factory = await ethers.getContractFactory("Timelock");
    await expect(factory.deploy(owner.address, 0))
      .to.be.revertedWithCustomError(factory, "InvalidDelay");
  });

  it("queues, waits and executes a delayed call", async function () {
    const { timelock, target } = await deploy();
    const data = target.interface.encodeFunctionData("increment");
    const latest = await ethers.provider.getBlock("latest");
    const eta = latest.timestamp + DELAY + 5;
    const targetAddr = await target.getAddress();

    await expect(timelock.queue(targetAddr, 0, data, eta)).to.emit(timelock, "Queued");
    await expect(timelock.execute(targetAddr, 0, data, eta))
      .to.be.revertedWithCustomError(timelock, "TooEarly");

    await ethers.provider.send("evm_setNextBlockTimestamp", [eta]);
    await expect(timelock.execute(targetAddr, 0, data, eta)).to.emit(timelock, "Executed");
    expect(await target.counter()).to.equal(1n);
  });

  it("lets the owner change the delay", async function () {
    const { timelock } = await deploy();
    await expect(timelock.setDelay(120)).to.emit(timelock, "DelayUpdated").withArgs(DELAY, 120);
    expect(await timelock.delay()).to.equal(120);
    await expect(timelock.setDelay(0)).to.be.revertedWithCustomError(timelock, "InvalidDelay");
  });

  it("cancels a queued operation and rejects strangers", async function () {
    const { timelock, target, outsider } = await deploy();
    const data = "0x";
    const latest = await ethers.provider.getBlock("latest");
    const eta = latest.timestamp + DELAY + 5;
    const id = await timelock.hashOperation(await target.getAddress(), 0, data, eta);

    await expect(timelock.connect(outsider).queue(await target.getAddress(), 0, data, eta))
      .to.be.revertedWithCustomError(timelock, "NotOwner");

    await timelock.queue(await target.getAddress(), 0, data, eta);
    await timelock.cancel(id);
    await expect(timelock.execute(await target.getAddress(), 0, data, eta))
      .to.be.revertedWithCustomError(timelock, "NotQueued");
  });
});
