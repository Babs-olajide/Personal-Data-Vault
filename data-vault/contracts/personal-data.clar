;; Personal Data Vault Smart Contract
;; Secure storage and access control for personal data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-vault-not-found (err u102))
(define-constant err-data-not-found (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-expiry (err u105))
(define-constant err-access-expired (err u106))
(define-constant err-self-access (err u107))
(define-constant err-invalid-input (err u108))
(define-constant err-invalid-hash (err u109))
(define-constant err-invalid-metadata (err u110))

;; Data Variables
(define-data-var vault-count uint u0)
(define-data-var access-grant-count uint u0)

;; Data Maps
(define-map vaults
  { owner: principal, vault-id: uint }
  {
    data-hash: (string-ascii 64),
    metadata: (string-utf8 256),
    encrypted: bool,
    created-at: uint,
    updated-at: uint,
    active: bool
  }
)

(define-map vault-access
  { vault-owner: principal, vault-id: uint, accessor: principal }
  {
    granted-at: uint,
    expires-at: uint,
    access-level: (string-ascii 20),
    active: bool
  }
)

(define-map user-vault-ids
  { owner: principal }
  { vault-ids: (list 100 uint) }
)

(define-map access-logs
  { log-id: uint }
  {
    vault-owner: principal,
    vault-id: uint,
    accessor: principal,
    action: (string-ascii 20),
    timestamp: uint
  }
)

;; Private Functions
(define-private (is-vault-owner (owner principal) (vault-id uint))
  (is-some (map-get? vaults { owner: owner, vault-id: vault-id }))
)

(define-private (has-valid-access (vault-owner principal) (vault-id uint) (accessor principal))
  (match (map-get? vault-access { vault-owner: vault-owner, vault-id: vault-id, accessor: accessor })
    access-data
      (and
        (get active access-data)
        (> (get expires-at access-data) block-height)
      )
    false
  )
)

(define-private (add-vault-id-to-user (owner principal) (vault-id uint))
  (let ((current-ids (default-to { vault-ids: (list) } (map-get? user-vault-ids { owner: owner }))))
    (map-set user-vault-ids
      { owner: owner }
      { vault-ids: (unwrap-panic (as-max-len? (append (get vault-ids current-ids) vault-id) u100)) }
    )
  )
)

(define-private (log-access (vault-owner principal) (vault-id uint) (accessor principal) (action (string-ascii 20)))
  (let ((log-id (var-get access-grant-count)))
    (map-set access-logs
      { log-id: log-id }
      {
        vault-owner: vault-owner,
        vault-id: vault-id,
        accessor: accessor,
        action: action,
        timestamp: block-height
      }
    )
    (var-set access-grant-count (+ log-id u1))
    true
  )
)

(define-private (validate-data-hash (data-hash (string-ascii 64)))
  (> (len data-hash) u0)
)

(define-private (validate-metadata (metadata (string-utf8 256)))
  (>= (len metadata) u0)
)

(define-private (validate-access-level (access-level (string-ascii 20)))
  (> (len access-level) u0)
)

;; Public Functions

;; Create a new data vault
(define-public (create-vault (data-hash (string-ascii 64)) (metadata (string-utf8 256)) (encrypted bool))
  (let ((vault-id (var-get vault-count))
        (checked-hash data-hash)
        (checked-metadata metadata)
        (checked-encrypted encrypted))
    (asserts! (validate-data-hash checked-hash) err-invalid-hash)
    (asserts! (validate-metadata checked-metadata) err-invalid-metadata)
    (asserts! (is-none (map-get? vaults { owner: tx-sender, vault-id: vault-id })) err-already-exists)
    (map-set vaults
      { owner: tx-sender, vault-id: vault-id }
      {
        data-hash: checked-hash,
        metadata: checked-metadata,
        encrypted: checked-encrypted,
        created-at: block-height,
        updated-at: block-height,
        active: true
      }
    )
    (add-vault-id-to-user tx-sender vault-id)
    (log-access tx-sender vault-id tx-sender "create")
    (var-set vault-count (+ vault-id u1))
    (ok vault-id)
  )
)

;; Update vault data
(define-public (update-vault (vault-id uint) (data-hash (string-ascii 64)) (metadata (string-utf8 256)))
  (let ((checked-id vault-id)
        (checked-hash data-hash)
        (checked-metadata metadata)
        (vault-data (unwrap! (map-get? vaults { owner: tx-sender, vault-id: checked-id }) err-vault-not-found)))
    (asserts! (validate-data-hash checked-hash) err-invalid-hash)
    (asserts! (validate-metadata checked-metadata) err-invalid-metadata)
    (asserts! (get active vault-data) err-not-authorized)
    (map-set vaults
      { owner: tx-sender, vault-id: checked-id }
      (merge vault-data { data-hash: checked-hash, metadata: checked-metadata, updated-at: block-height })
    )
    (log-access tx-sender checked-id tx-sender "update")
    (ok true)
  )
)

;; Grant access to another user
(define-public (grant-access (vault-id uint) (accessor principal) (duration uint) (access-level (string-ascii 20)))
  (let ((checked-id vault-id)
        (checked-accessor accessor)
        (checked-duration duration)
        (checked-level access-level)
        (vault-data (unwrap! (map-get? vaults { owner: tx-sender, vault-id: checked-id }) err-vault-not-found)))
    (asserts! (validate-access-level checked-level) err-invalid-input)
    (asserts! (get active vault-data) err-not-authorized)
    (asserts! (not (is-eq tx-sender checked-accessor)) err-self-access)
    (asserts! (> checked-duration u0) err-invalid-expiry)
    (map-set vault-access
      { vault-owner: tx-sender, vault-id: checked-id, accessor: checked-accessor }
      {
        granted-at: block-height,
        expires-at: (+ block-height checked-duration),
        access-level: checked-level,
        active: true
      }
    )
    (log-access tx-sender checked-id checked-accessor "grant")
    (ok true)
  )
)

;; Revoke access from a user
(define-public (revoke-access (vault-id uint) (accessor principal))
  (let (
    (checked-id vault-id)
    (checked-accessor accessor)
    (vault-data (unwrap! (map-get? vaults { owner: tx-sender, vault-id: checked-id }) err-vault-not-found))
    (access-data (unwrap! (map-get? vault-access { vault-owner: tx-sender, vault-id: checked-id, accessor: checked-accessor }) err-not-authorized))
  )
    (map-set vault-access
      { vault-owner: tx-sender, vault-id: checked-id, accessor: checked-accessor }
      (merge access-data { active: false })
    )
    (log-access tx-sender checked-id checked-accessor "revoke")
    (ok true)
  )
)

;; Access vault data (read)
(define-public (access-vault (vault-owner principal) (vault-id uint))
  (let ((checked-owner vault-owner)
        (checked-id vault-id)
        (vault-data (unwrap! (map-get? vaults { owner: checked-owner, vault-id: checked-id }) err-vault-not-found)))
    (asserts! (get active vault-data) err-not-authorized)
    (asserts! (or 
      (is-eq tx-sender checked-owner)
      (has-valid-access checked-owner checked-id tx-sender)
    ) err-not-authorized)
    (log-access checked-owner checked-id tx-sender "access")
    (ok vault-data)
  )
)

;; Deactivate vault
(define-public (deactivate-vault (vault-id uint))
  (let ((checked-id vault-id)
        (vault-data (unwrap! (map-get? vaults { owner: tx-sender, vault-id: checked-id }) err-vault-not-found)))
    (map-set vaults
      { owner: tx-sender, vault-id: checked-id }
      (merge vault-data { active: false, updated-at: block-height })
    )
    (log-access tx-sender checked-id tx-sender "deactivate")
    (ok true)
  )
)

;; Reactivate vault
(define-public (reactivate-vault (vault-id uint))
  (let ((checked-id vault-id)
        (vault-data (unwrap! (map-get? vaults { owner: tx-sender, vault-id: checked-id }) err-vault-not-found)))
    (map-set vaults
      { owner: tx-sender, vault-id: checked-id }
      (merge vault-data { active: true, updated-at: block-height })
    )
    (log-access tx-sender checked-id tx-sender "reactivate")
    (ok true)
  )
)

;; Read-only Functions

;; Get vault details
(define-read-only (get-vault (owner principal) (vault-id uint))
  (ok (map-get? vaults { owner: owner, vault-id: vault-id }))
)

;; Get access details
(define-read-only (get-access-info (vault-owner principal) (vault-id uint) (accessor principal))
  (ok (map-get? vault-access { vault-owner: vault-owner, vault-id: vault-id, accessor: accessor }))
)

;; Get user's vault IDs
(define-read-only (get-user-vaults (owner principal))
  (ok (map-get? user-vault-ids { owner: owner }))
)

;; Check if user has access
(define-read-only (check-access (vault-owner principal) (vault-id uint) (accessor principal))
  (let ((checked-owner vault-owner)
        (checked-id vault-id)
        (checked-accessor accessor))
    (ok (or
      (is-eq checked-accessor checked-owner)
      (has-valid-access checked-owner checked-id checked-accessor)
    ))
  )
)

;; Get access log
(define-read-only (get-access-log (log-id uint))
  (ok (map-get? access-logs { log-id: log-id }))
)

;; Get total vault count
(define-read-only (get-vault-count)
  (ok (var-get vault-count))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)