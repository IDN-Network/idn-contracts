# idn-contracts

Lightweight, dependency-free Solidity contract templates for the **IDN ecosystem**
(an EVM-compatible network built on Hyperledger Besu).

| Contract | Path | What it provides |
|----------|------|------------------|
| `IDNToken` | `contracts/token/IDNToken.sol` | Capped, owner-mintable ERC-20 with burn and allowance helpers |
| `IDNNFT` | `contracts/token/IDNNFT.sol` | Minimal ERC-721 + Metadata collection, safe transfers, sequential minting |
| `MultiSigWallet` | `contracts/wallet/MultiSigWallet.sol` | M-of-N wallet: submit, confirm, revoke, execute |
| `TokenBridge` | `contracts/bridge/TokenBridge.sol` | Pausable lock-and-release bridge with relayer quorum and replay protection |
| `TokenVesting` | `contracts/token/TokenVesting.sol` | Linear ERC-20 vesting wallet with an optional cliff |
| `Timelock` | `contracts/governance/Timelock.sol` | Delayed queue / execute / cancel for owner-controlled calls |

Shared helpers live in `contracts/utils/` (`Ownable`, `ReentrancyGuard`,
`Pausable`, `MerkleProof`, `AccessControl`, `SafeTransfer`, `RateLimiter`)
and `contracts/interfaces/` (`IERC20`, `IERC721Receiver`).

## Design choices

- **No OpenZeppelin dependency.** Each contract is self-contained so it is easy to
  read, audit and vendor. Errors are custom errors (cheaper than revert strings).
- **Checks-effects-interactions** everywhere external calls are made, plus
  `nonReentrant` on value-moving entry points.
- **Replay protection in the bridge.** Withdrawal ids bind `chainid`, the bridge
  address, recipient, amount and nonce, and can be processed exactly once.
- **Safe defaults.** A zero threshold is rejected, and relayer removal cannot drop
  the quorum below the threshold.

## Quickstart

Requires Node.js 18+ (20 LTS recommended).

```bash
npm install
npm run compile
npm test
npm run deploy:local
```

Deploy to an IDN / Besu RPC by adding a network to `hardhat.config.js`:

```js
networks: {
  idn: { url: "http://127.0.0.1:8545", accounts: [process.env.PRIVATE_KEY] },
}
```

then `npx hardhat run scripts/deploy.js --network idn`.

## Status

These are **templates for learning and prototyping**. They have not been
independently audited. Review and audit them before holding real value on a
production network.

## Windows note

If `npm test` fails with *"Cannot find native binding"*, install the matching
Hardhat native binding for your platform, for example:

```bash
npm install --no-save @nomicfoundation/edr-win32-x64-msvc@0.26.0
```

## License

MIT, see [`LICENSE`](LICENSE).
