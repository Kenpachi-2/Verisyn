# Verisyn — Onyx testnet deployment plan

**Status: prepared, not deployed.** This document is a deployment checklist. No transaction has been signed or broadcast. The deployer wallet is confirmed by the maintainer as controlled by them, but no private key or signing capability has been shared.

## Target

- Network: Gno Onyx testnet
- Chain ID: `onyx-1`
- RPC: `https://rpc.onyx.testnets.gno.land:443`
- Realm path: `gno.land/r/g1vfxnumezmdrtf3l2rncqe7p2ag2cksfcfjc4m0/credentials`
- Package directory: `contracts/credentials`
- Package module: `gno.land/r/g1vfxnumezmdrtf3l2rncqe7p2ag2cksfcfjc4m0/credentials`

The package module in `gnomod.toml`, the `-pkgpath` passed to `addpkg`, and the final package name `credentials` must match exactly.

## Critical administrator decision

The realm's `init(cur)` function sets `admin = cur.Previous().Address()`. The deploying account therefore becomes the initial bootstrap administrator. This account must remain available to perform the one-time `SetupGovernance` call after deployment.

`SetupGovernance` installs:
- Three registered administrators, who govern issuer approval and disabling through proposals.
- Three separate recovery guardians, who can authorize administrator recovery.

All six addresses must be non-empty and distinct. Once governance is initialized, the deployer's direct issuer-administration privileges are disabled. Governance proposals require approval from all three registered administrators.

### Administrator recovery

The recovery mechanism allows the administrator set to be replaced if necessary:

- One registered guardian starts recovery and counts as the first approval.
- A second distinct guardian's approval immediately freezes administrator actions.
- A seven-day security delay begins after the second approval.
- Recovery can be executed by any caller after the delay and before the 14-day recovery expiry.
- Two guardian approvals can cancel a recovery after it has received its second approval.
- Successful recovery replaces the administrators but leaves the guardian set unchanged.

The deployer must retain access to the signing wallet until `SetupGovernance` has been successfully called. The six governance addresses must be independently verified before initialization.

The address embedded in the intended path is:

```text
g1vfxnumezmdrtf3l2rncqe7p2ag2cksfcfjc4m0

## Before any deployment

- Review [SECURITY.md](./SECURITY.md). This contract is experimental and unaudited.
- Confirm the current network details in the [official Gno network list](https://docs.gno.land/resources/gnoland-networks/).
- Use a dedicated Onyx testnet wallet. Never reuse a wallet holding valuable assets.
- Never share or paste a mnemonic, seed phrase, private key, or wallet export into GitHub, chat, or environment variables.
- Confirm the wallet address locally in Adena or `gnokey list`; do not infer it from a key label.
- Fund only that address through the [official Gno Faucet Hub](https://faucet.gno.land/) with the Onyx (`onyx-1`) network selected.
- Check the balance before deployment.

## Simulation only — does not publish the realm

The official Gno v1.7.0 CLI documents `-simulate only` as the dry-run mode. The current Onyx guide gives 5,000,000 gas wanted and 5,000 ugnot as example starting values; simulation results, not these examples, determine the final transaction parameters.

Run from the package directory after installing the official Gno toolchain:

```sh
cd contracts/credentials

gnokey query bank/balances/g1vfxnumezmdrtf3l2rncqe7p2ag2cksfcfjc4m0 \
  -remote https://rpc.onyx.testnets.gno.land:443

gnokey maketx addpkg \
  -pkgpath "gno.land/r/g1vfxnumezmdrtf3l2rncqe7p2ag2cksfcfjc4m0/credentials" \
  -pkgdir . \
  -gas-wanted 5000000 \
  -gas-fee 5000ugnot \
  -chainid onyx-1 \
  -remote https://rpc.onyx.testnets.gno.land:443 \
  -simulate only \
  <YOUR_LOCAL_KEY_NAME>
```

Replace `<YOUR_LOCAL_KEY_NAME>` with the local key alias shown by `gnokey list` on the machine that holds the wallet key. This is a local alias, not a secret. The `-simulate only` flag is essential: it signs and simulates locally but does not broadcast. The simulation must use the actual wallet that controls this namespace; a different temporary key cannot authorize this address-based package path. The maintainer's wallet key is not present in the build sandbox and must never be uploaded or shared to make this work.

Review the simulation output:
- Confirm the package path is exactly the target path above.
- Record the suggested gas wanted and gas fee; use the simulation's suggested values, not the example values, for a later transaction.
- Record the storage fee/deposit. Set an explicit `-max-deposit` on the eventual deployment transaction to a maintainer-approved cap based on the simulation.
- Stop if the package path, signer, gas estimate, storage deposit, or any other output is unexpected.

## Broadcast gate

**Do not run an actual `addpkg` transaction until the maintainer has explicitly approved the exact signer address, realm path, gas limit, gas fee, and maximum storage deposit after reviewing the simulation.**

The actual transaction is the same `gnokey maketx addpkg` command with:
- `-simulate only` removed,
- the simulation-derived `-gas-wanted` and `-gas-fee`,
- an explicit approved `-max-deposit <amount>ugnot`.

That command signs and broadcasts a state-changing transaction. No command with broadcasting enabled is run as part of this preparation.

## After an approved deployment

1. Save the transaction hash, block height, package path, signer address, gas used, storage deposit, and deployment date in the release record.
2. Confirm the realm exists using the Onyx RPC and browse it at:
   `https://onyx.testnets.gno.land/r/g1vfxnumezmdrtf3l2rncqe7p2ag2cksfcfjc4m0/credentials`
3. 3. 3. Before opening issuer registration, call `SetupGovernance` from the original deployer account with three verified administrator addresses and three verified recovery guardian addresses.

The three administrators and three guardians must be six distinct addresses, independently verified before initialization.
4. Confirm the governance initialization transaction succeeded. Record its transaction hash and the six configured public addresses in the release record.
5. Verify that configured administrators can create governance proposals and unregistered accounts cannot.
6. Test guardian recovery on testnet, including its approval threshold, administrator freeze, security delay, expiry, and cancellation.
7. Query `IsCredentialValid` for a deliberately nonexistent test ID and confirm it returns `false`.
8. Only then update the frontend's live status to reflect that the realm has been deployed and initialized.

Deployment alone does not make Verisyn production-ready. The recovery mechanism does not replace an independent multisig arrangement or professional security audit. The frontend currently checks registry validity only; document digest comparison, issuer due diligence, holder consent, secure off-chain storage, independent security review, and operational governance safeguards remain outstanding.
