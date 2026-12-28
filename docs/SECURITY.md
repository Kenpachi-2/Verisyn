# Security and privacy notes

**This is experimental software. It is not audited and must not be used for production credentials.**

## Non-negotiable privacy rules

- Never store certificate PDFs, names, email addresses, dates of birth, student numbers, or other personal information directly on-chain.
- Do not place private storage URLs, encryption keys, access tokens, or secrets in contract state.
- Treat public hashes as potentially linkable data. Hashing is not anonymisation.
- Use explicit holder consent and narrowly scoped sharing when the off-chain credential presentation layer is implemented.
- Do not upload real personal credentials to GitHub issues, pull requests, test fixtures, or public demos.

## Contract security

- Crossing functions must validate the current realm context using `cur.IsCurrent()`.
- Authorise the immediate caller with `cur.Previous().Address()`; do not use the transaction origin as a substitute for caller authentication.
- Check permissions and validate all input before mutating state.
- Use panic/revert semantics for failed state-changing operations; returning an error after mutation does not automatically roll back prior state changes.
- Ensure only an authorised issuer can issue credentials and only the issuer can revoke its own credentials.
- Treat issuer approval as an administrative trust decision, not proof of legal accreditation.
- Add tests for unauthorised callers, duplicate IDs, invalid digests, expiry boundaries, revocation, and admin actions before testnet deployment.

## Credential integrity

The registry stores a digest, not the original document. A future credential format should define canonical serialisation and use a modern cryptographic digest. The verifier must recompute the digest from the exact canonical payload. Do not hash an arbitrary PDF byte stream in one component and a re-serialised JSON object in another.

## Operational security

- Never commit seed phrases, private keys, wallet exports, RPC credentials, or production secrets.
- Use a dedicated testnet wallet with no valuable assets.
- Confirm the target chain ID and RPC endpoint before signing transactions.
- Initialize governance immediately after deployment, before opening issuer registration. The original deployer must call `SetupGovernance` exactly once.
- Configure three administrators and three recovery guardians. All six addresses must be non-empty, distinct, independently verified, and controlled by appropriately secured wallets.
- Record the governance initialization transaction and all six public addresses. Verify the configuration before allowing registry use.
- After initialization, issuer approval and disabling must go through proposals approved by all three administrators.
- Protect guardian keys carefully. Two distinct guardian approvals trigger an immediate administrator-action freeze and a seven-day recovery delay. Recovery expires after 14 days unless executed; two guardians can approve cancellation.
- Test the recovery process on testnet, including approval thresholds, freeze, delay, expiry, cancellation, and administrator replacement.
- Keep the guardian set secure and independently controlled. Administrator recovery does not replace multisig or other key-management safeguards.
- Obtain an independent review and run adversarial tests before production deployment.

## Responsible disclosure

Please do not publish exploitable vulnerabilities in public issues. Contact the maintainers privately first and include a clear reproduction and impact assessment.
