# Personal Data Vault Smart Contract

A secure, decentralized personal data storage system built on the Stacks blockchain using Clarity smart contracts. This contract enables users to create encrypted data vaults with granular access control and comprehensive audit logging.

## Overview

The Personal Data Vault contract provides a trustless solution for managing sensitive personal data on-chain. Users can store encrypted data hashes, grant time-limited access to specific parties, and maintain complete ownership and control over their information.

## Key Features

### 🔐 Secure Vault Management
- Create unlimited personal data vaults with encrypted data hashes
- Store metadata alongside encrypted content
- Deactivate/reactivate vaults without data loss
- Automatic timestamp tracking for creation and updates

### 🎯 Granular Access Control
- Grant time-limited access to specific users
- Define custom access levels (read, write, admin, etc.)
- Revoke access permissions at any time
- Self-access prevention for security
- Automatic expiry based on block height

### 📊 Audit & Compliance
- Comprehensive access logging for all operations
- Track who accessed what data and when
- Immutable audit trail for compliance requirements
- Query historical access patterns

### ✅ Input Validation
- All user inputs are validated before processing
- Protection against invalid data hashes and metadata
- Security checks on access levels and durations
- Warning-free code verified by Clarity analyzer

## Contract Architecture

### Data Structures

**Vaults Map**
```clarity
{ owner: principal, vault-id: uint } => {
  data-hash: string-ascii 64,
  metadata: string-utf8 256,
  encrypted: bool,
  created-at: uint,
  updated-at: uint,
  active: bool
}
```

**Vault Access Map**
```clarity
{ vault-owner: principal, vault-id: uint, accessor: principal } => {
  granted-at: uint,
  expires-at: uint,
  access-level: string-ascii 20,
  active: bool
}
```

## Public Functions

### Vault Operations

#### `create-vault`
```clarity
(create-vault (data-hash (string-ascii 64)) (metadata (string-utf8 256)) (encrypted bool))
```
Creates a new data vault and returns the vault ID.

**Parameters:**
- `data-hash`: SHA-256 hash of encrypted data (64 characters)
- `metadata`: Human-readable description (max 256 characters)
- `encrypted`: Boolean flag indicating if data is encrypted

**Returns:** `(ok uint)` - The new vault ID

**Errors:**
- `err-invalid-hash` (u109): Invalid data hash format
- `err-invalid-metadata` (u110): Invalid metadata format
- `err-already-exists` (u104): Vault ID collision

---

#### `update-vault`
```clarity
(update-vault (vault-id uint) (data-hash (string-ascii 64)) (metadata (string-utf8 256)))
```
Updates an existing vault's data and metadata.

**Parameters:**
- `vault-id`: ID of the vault to update
- `data-hash`: New encrypted data hash
- `metadata`: Updated metadata

**Returns:** `(ok true)`

**Errors:**
- `err-vault-not-found` (u102): Vault doesn't exist
- `err-not-authorized` (u101): Vault is inactive or not owned by caller

---

#### `deactivate-vault`
```clarity
(deactivate-vault (vault-id uint))
```
Deactivates a vault, preventing access while preserving data.

**Returns:** `(ok true)`

---

#### `reactivate-vault`
```clarity
(reactivate-vault (vault-id uint))
```
Reactivates a previously deactivated vault.

**Returns:** `(ok true)`

---

### Access Control

#### `grant-access`
```clarity
(grant-access (vault-id uint) (accessor principal) (duration uint) (access-level (string-ascii 20)))
```
Grants time-limited access to another user.

**Parameters:**
- `vault-id`: Vault to share
- `accessor`: Principal to grant access to
- `duration`: Access duration in blocks
- `access-level`: Access type (e.g., "read", "write", "admin")

**Returns:** `(ok true)`

**Errors:**
- `err-self-access` (u107): Cannot grant access to yourself
- `err-invalid-expiry` (u105): Duration must be greater than 0
- `err-invalid-input` (u108): Invalid access level

---

#### `revoke-access`
```clarity
(revoke-access (vault-id uint) (accessor principal))
```
Revokes previously granted access.

**Returns:** `(ok true)`

---

#### `access-vault`
```clarity
(access-vault (vault-owner principal) (vault-id uint))
```
Retrieves vault data if authorized. Logs the access attempt.

**Returns:** `(ok vault-data)`

**Errors:**
- `err-not-authorized` (u101): No valid access permission

---

## Read-Only Functions

### `get-vault`
Returns vault details for a specific owner and vault ID.

### `get-access-info`
Returns access permission details for a specific accessor.

### `get-user-vaults`
Returns list of all vault IDs owned by a user (max 100).

### `check-access`
Verifies if a user has valid access to a vault.

### `get-access-log`
Retrieves a specific access log entry.

### `get-vault-count`
Returns the total number of vaults created.

### `get-contract-owner`
Returns the contract deployer's principal.

---

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Operation restricted to contract owner |
| u101 | `err-not-authorized` | Caller lacks permission |
| u102 | `err-vault-not-found` | Vault doesn't exist |
| u103 | `err-data-not-found` | Data entry not found |
| u104 | `err-already-exists` | Resource already exists |
| u105 | `err-invalid-expiry` | Invalid expiration duration |
| u106 | `err-access-expired` | Access permission expired |
| u107 | `err-self-access` | Cannot grant access to self |
| u108 | `err-invalid-input` | Invalid input parameter |
| u109 | `err-invalid-hash` | Invalid data hash format |
| u110 | `err-invalid-metadata` | Invalid metadata format |

---

## Usage Examples

### Creating a Vault
```clarity
;; Store encrypted medical records
(contract-call? .personal-data-vault create-vault
  "a3f5b8c9d2e1f4a7b6c5d8e9f2a1b4c7d6e9f8a5b2c1d4e7f6a9b8c5d2e1f4a7"
  u"Medical Records - Annual Checkup 2025"
  true
)
;; Returns: (ok u0)
```

### Granting Access
```clarity
;; Grant doctor read access for 1000 blocks (~1 week)
(contract-call? .personal-data-vault grant-access
  u0
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u1000
  "read"
)
```

### Accessing Vault Data
```clarity
;; Retrieve vault data
(contract-call? .personal-data-vault access-vault
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u0
)
```

### Checking Access
```clarity
;; Verify access permissions
(contract-call? .personal-data-vault check-access
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u0
  tx-sender
)
```

---

## Security Considerations

### ✅ Best Practices
- **Always encrypt data** before storing hashes on-chain
- **Use strong encryption** (AES-256 or better) for sensitive data
- **Store encryption keys** off-chain in secure key management systems
- **Limit access duration** to minimum necessary timeframes
- **Regular audits** of access logs for suspicious activity
- **Revoke access** immediately when no longer needed

### ⚠️ Important Notes
- Only **data hashes** are stored on-chain, not actual data
- The contract cannot decrypt data - encryption is external
- Access control is enforced at smart contract level
- Block height is used for expiry (approximately 10 minutes per block)
- Maximum 100 vaults per user (can be increased if needed)

---

## Deployment

### Prerequisites
- Stacks blockchain node or access to testnet/mainnet
- Clarinet CLI for testing
- Stacks wallet for deployment

### Testing
```bash
clarinet check
clarinet test
```

### Deploy
```bash
clarinet deploy --network testnet
```

---

## Use Cases

1. **Healthcare**: Store encrypted medical records with time-limited doctor access
2. **Legal**: Manage sensitive legal documents with controlled sharing
3. **Financial**: Secure financial records with auditor access
4. **Identity**: Self-sovereign identity data management
5. **Corporate**: Employee data vaults with HR access control
6. **Academic**: Student records with institution access
7. **Personal**: General secure document storage

---

## Roadmap

- [ ] Multi-signature access requirements
- [ ] Role-based access control (RBAC)
- [ ] Batch operations for multiple vaults
- [ ] Access delegation (allow accessors to re-grant access)
- [ ] Vault sharing groups
- [ ] Emergency access procedures
- [ ] Data migration between vaults
