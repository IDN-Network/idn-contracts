const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("IDNNFT", function () {
  async function deploy() {
    const [owner, alice, bob, carol] = await ethers.getSigners();
    const nft = await ethers.deployContract("IDNNFT", [
      "IDN Collectible",
      "IDNC",
      "ipfs://base/",
      owner.address,
    ]);
    return { nft, owner, alice, bob, carol };
  }

  it("exposes metadata and ERC-165 interfaces", async function () {
    const { nft } = await deploy();
    expect(await nft.name()).to.equal("IDN Collectible");
    expect(await nft.symbol()).to.equal("IDNC");
    expect(await nft.supportsInterface("0x80ac58cd")).to.equal(true); // ERC-721
    expect(await nft.supportsInterface("0x5b5e139f")).to.equal(true); // Metadata
    expect(await nft.supportsInterface("0x01ffc9a7")).to.equal(true); // ERC-165
    expect(await nft.supportsInterface("0xffffffff")).to.equal(false);
  });

  it("mints sequential ids starting at 1 (owner only)", async function () {
    const { nft, owner, alice } = await deploy();
    await expect(nft.connect(alice).mint(alice.address))
      .to.be.revertedWithCustomError(nft, "NotOwner");

    await nft.mint(alice.address);
    await nft.mint(alice.address);
    expect(await nft.ownerOf(1)).to.equal(alice.address);
    expect(await nft.ownerOf(2)).to.equal(alice.address);
    expect(await nft.balanceOf(alice.address)).to.equal(2n);
    expect(await nft.nextTokenId()).to.equal(3n);
    expect(await nft.balanceOf(owner.address)).to.equal(0n);
  });

  it("lets the owner update the base URI", async function () {
    const { nft, owner, alice } = await deploy();
    await nft.mint(alice.address);
    await expect(nft.setBaseURI("ipfs://next/"))
      .to.emit(nft, "BaseURIUpdated")
      .withArgs("ipfs://next/");
    expect(await nft.tokenURI(1)).to.equal("ipfs://next/1");
    await expect(nft.connect(alice).setBaseURI("ipfs://nope/"))
      .to.be.revertedWithCustomError(nft, "NotOwner");
    expect(owner.address).to.equal(await nft.owner());
  });

  it("returns tokenURI as baseURI plus id", async function () {
    const { nft, alice } = await deploy();
    for (let i = 0; i < 10; i++) {
      await nft.mint(alice.address);
    }
    expect(await nft.tokenURI(1)).to.equal("ipfs://base/1");
    expect(await nft.tokenURI(10)).to.equal("ipfs://base/10");
  });

  it("reverts ownerOf for a nonexistent token", async function () {
    const { nft } = await deploy();
    await expect(nft.ownerOf(99)).to.be.revertedWithCustomError(nft, "NotFound");
  });

  it("transfers by owner and clears the previous approval", async function () {
    const { nft, alice, bob, carol } = await deploy();
    await nft.mint(alice.address);
    await nft.connect(alice).approve(carol.address, 1);
    expect(await nft.getApproved(1)).to.equal(carol.address);

    await nft.connect(alice).transferFrom(alice.address, bob.address, 1);
    expect(await nft.ownerOf(1)).to.equal(bob.address);
    expect(await nft.getApproved(1)).to.equal(ethers.ZeroAddress);
  });

  it("lets an approved operator transfer", async function () {
    const { nft, alice, bob, carol } = await deploy();
    await nft.mint(alice.address);
    await nft.connect(alice).setApprovalForAll(carol.address, true);
    expect(await nft.isApprovedForAll(alice.address, carol.address)).to.equal(true);

    await nft.connect(carol).transferFrom(alice.address, bob.address, 1);
    expect(await nft.ownerOf(1)).to.equal(bob.address);
  });

  it("rejects transfers from unauthorized callers and wrong owners", async function () {
    const { nft, alice, bob, carol } = await deploy();
    await nft.mint(alice.address);
    await expect(nft.connect(carol).transferFrom(alice.address, bob.address, 1))
      .to.be.revertedWithCustomError(nft, "NotAuthorized");
    await expect(nft.connect(alice).transferFrom(bob.address, carol.address, 1))
      .to.be.revertedWithCustomError(nft, "WrongFrom");
  });

  it("safe-transfers to a contract that accepts the token", async function () {
    const { nft, alice } = await deploy();
    const receiver = await ethers.deployContract("ERC721ReceiverMock", [true]);
    await nft.mint(alice.address);
    await nft.connect(alice)["safeTransferFrom(address,address,uint256)"](
      alice.address,
      await receiver.getAddress(),
      1
    );
    expect(await nft.ownerOf(1)).to.equal(await receiver.getAddress());
    expect(await receiver.lastTokenId()).to.equal(1n);
  });

  it("reverts safe transfer when the receiver rejects it", async function () {
    const { nft, alice } = await deploy();
    const receiver = await ethers.deployContract("ERC721ReceiverMock", [false]);
    await nft.mint(alice.address);
    await expect(
      nft.connect(alice)["safeTransferFrom(address,address,uint256)"](
        alice.address,
        await receiver.getAddress(),
        1
      )
    ).to.be.revertedWithCustomError(nft, "ReceiverRejected");
  });

  it("burns by owner and removes the token", async function () {
    const { nft, alice } = await deploy();
    await nft.mint(alice.address);
    await nft.connect(alice).burn(1);
    expect(await nft.balanceOf(alice.address)).to.equal(0n);
    await expect(nft.ownerOf(1)).to.be.revertedWithCustomError(nft, "NotFound");
  });
});
