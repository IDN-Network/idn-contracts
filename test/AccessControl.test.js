const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("AccessControl", function () {
  async function deploy() {
    const [admin, minter, outsider] = await ethers.getSigners();
    const access = await ethers.deployContract("AccessControlMock", [admin.address]);
    const minterRole = await access.MINTER_ROLE();
    return { access, admin, minter, outsider, minterRole };
  }

  it("grants the default admin role to the constructor admin", async function () {
    const { access, admin } = await deploy();
    const adminRole = await access.DEFAULT_ADMIN_ROLE();
    expect(await access.hasRole(adminRole, admin.address)).to.equal(true);
  });

  it("lets the admin grant a role and the holder use it", async function () {
    const { access, admin, minter, minterRole } = await deploy();
    await expect(access.connect(admin).grantRole(minterRole, minter.address))
      .to.emit(access, "RoleGranted")
      .withArgs(minterRole, minter.address, admin.address);
    await access.connect(minter).mint();
    expect(await access.mintCount()).to.equal(1);
  });

  it("rejects role use and grants from unauthorized accounts", async function () {
    const { access, minter, outsider, minterRole } = await deploy();
    await expect(access.connect(minter).mint())
      .to.be.revertedWithCustomError(access, "MissingRole");
    await expect(access.connect(outsider).grantRole(minterRole, minter.address))
      .to.be.revertedWithCustomError(access, "MissingRole");
  });

  it("revokes and renounces roles", async function () {
    const { access, admin, minter, minterRole } = await deploy();
    await access.connect(admin).grantRole(minterRole, minter.address);
    await access.connect(admin).revokeRole(minterRole, minter.address);
    expect(await access.hasRole(minterRole, minter.address)).to.equal(false);

    await access.connect(admin).grantRole(minterRole, minter.address);
    await access.connect(minter).renounceRole(minterRole, minter.address);
    expect(await access.hasRole(minterRole, minter.address)).to.equal(false);
  });
});
