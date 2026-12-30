// Deploy the IDN contract templates to the configured Hardhat network.
//
// Usage:
//   npx hardhat run scripts/deploy.js                 # in-memory hardhat network
//   npx hardhat run scripts/deploy.js --network <name> # e.g. an IDN Besu RPC
const { ethers } = require("hardhat");

async function main() {
  const [deployer, ...rest] = await ethers.getSigners();
  const network = await ethers.provider.getNetwork();
  console.log(`Deployer: ${deployer.address} (chainId ${network.chainId})`);

  const token = await ethers.deployContract("IDNToken", [
    deployer.address,
    ethers.parseEther("1000000000"), // cap: 1B IDN
    ethers.parseEther("100000000"), // initial supply: 100M IDN
  ]);
  await token.waitForDeployment();
  console.log(`IDNToken        : ${await token.getAddress()}`);

  const nft = await ethers.deployContract("IDNNFT", [
    "IDN Collectible",
    "IDNC",
    "ipfs://CHANGE_ME/",
    deployer.address,
  ]);
  await nft.waitForDeployment();
  console.log(`IDNNFT          : ${await nft.getAddress()}`);

  // 2-of-3 multisig over the deployer and the first two extra accounts (if any).
  const owners = [deployer.address, ...rest.slice(0, 2).map((s) => s.address)];
  const multisig = await ethers.deployContract("MultiSigWallet", [owners, Math.min(2, owners.length)]);
  await multisig.waitForDeployment();
  console.log(`MultiSigWallet  : ${await multisig.getAddress()} (owners: ${owners.length})`);

  const bridge = await ethers.deployContract("TokenBridge", [
    deployer.address,
    await token.getAddress(),
    2,
  ]);
  await bridge.waitForDeployment();
  console.log(`TokenBridge     : ${await bridge.getAddress()}`);

  const latest = await ethers.provider.getBlock("latest");
  const vesting = await ethers.deployContract("TokenVesting", [
    deployer.address,
    await token.getAddress(),
    deployer.address,
    latest.timestamp,
    0,
    365 * 24 * 60 * 60,
  ]);
  await vesting.waitForDeployment();
  console.log(`TokenVesting    : ${await vesting.getAddress()}`);

  const timelock = await ethers.deployContract("Timelock", [deployer.address, 2 * 24 * 60 * 60]);
  await timelock.waitForDeployment();
  console.log(`Timelock        : ${await timelock.getAddress()}`);
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
