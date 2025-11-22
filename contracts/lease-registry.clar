;; title: lease-registry
;; version: 1.0.0
;; summary: Stores all active lease agreements immutably
;; description: Central registry for managing residential and commercial lease agreements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-unauthorized (err u304))
(define-constant err-lease-expired (err u305))
(define-constant err-lease-terminated (err u306))

;; Lease status types
(define-constant status-active u1)
(define-constant status-expired u2)
(define-constant status-terminated u3)
(define-constant status-renewed u4)

;; Lease types
(define-constant type-residential u1)
(define-constant type-commercial u2)

;; Data Variables
(define-data-var total-leases uint u0)
(define-data-var active-lease-count uint u0)
(define-data-var administrator principal contract-owner)

;; Data Maps

;; Main lease registry
(define-map leases
  { lease-id: uint }
  {
    property-id: uint,
    landlord: principal,
    tenant: principal,
    rent-amount: uint,
    security-deposit: uint,
    start-date: uint,
    end-date: uint,
    lease-type: uint,
    status: uint,
    created-at: uint,
    last-updated: uint,
    payment-day: uint,
    grace-period-days: uint
  }
)

;; Track leases by tenant
(define-map tenant-leases
  { tenant: principal, lease-id: uint }
  { active: bool }
)

;; Track leases by landlord
(define-map landlord-leases
  { landlord: principal, lease-id: uint }
  { active: bool }
)

;; Track leases by property
(define-map property-leases
  { property-id: uint, lease-id: uint }
  { active: bool }
)

;; Lease renewal history
(define-map lease-renewals
  { lease-id: uint, renewal-count: uint }
  {
    previous-lease-id: uint,
    renewed-at: uint,
    new-rent-amount: uint,
    new-end-date: uint
  }
)

;; Lease termination records
(define-map lease-terminations
  { lease-id: uint }
  {
    terminated-at: uint,
    terminated-by: principal,
    reason: (string-ascii 100),
    final-balance: uint
  }
)

;; Authorized property managers
(define-map property-managers
  { manager: principal, property-id: uint }
  { authorized: bool, granted-at: uint }
)

;; Private Functions

;; Check if caller is authorized (owner, landlord, or property manager)
(define-private (is-authorized-for-lease (caller principal) (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease-data
      (or
        (is-eq caller contract-owner)
        (is-eq caller (get landlord lease-data))
        (default-to false (get authorized (map-get? property-managers { manager: caller, property-id: (get property-id lease-data) })))
      )
    false
  )
)

;; Validate rent amount
(define-private (is-valid-rent (amount uint))
  (and (> amount u0) (< amount u10000000000))
)

;; Validate date range
(define-private (is-valid-date-range (start uint) (end uint))
  (< start end)
)

;; Validate lease type
(define-private (is-valid-lease-type (lease-type uint))
  (or (is-eq lease-type type-residential)
      (is-eq lease-type type-commercial))
)

;; Check if lease is active
(define-private (is-lease-active (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease-data (is-eq (get status lease-data) status-active)
    false
  )
)

;; Public Functions

;; Create a new lease agreement
(define-public (create-lease 
    (lease-id uint) 
    (property-id uint)
    (landlord principal)
    (tenant principal) 
    (rent-amount uint) 
    (security-deposit uint)
    (start-date uint) 
    (end-date uint)
    (lease-type uint)
    (payment-day uint)
    (grace-period-days uint))
  (let
    (
      (existing-lease (map-get? leases { lease-id: lease-id }))
      (current-time stacks-block-height)
    )
    (asserts! (is-none existing-lease) err-already-exists)
    (asserts! (is-valid-rent rent-amount) err-invalid-value)
    (asserts! (is-valid-date-range start-date end-date) err-invalid-value)
    (asserts! (is-valid-lease-type lease-type) err-invalid-value)
    (asserts! (<= payment-day u31) err-invalid-value)
    (asserts! (<= grace-period-days u30) err-invalid-value)
    
    ;; Create lease record
    (map-set leases
      { lease-id: lease-id }
      {
        property-id: property-id,
        landlord: landlord,
        tenant: tenant,
        rent-amount: rent-amount,
        security-deposit: security-deposit,
        start-date: start-date,
        end-date: end-date,
        lease-type: lease-type,
        status: status-active,
        created-at: current-time,
        last-updated: current-time,
        payment-day: payment-day,
        grace-period-days: grace-period-days
      }
    )
    
    ;; Link lease to tenant
    (map-set tenant-leases
      { tenant: tenant, lease-id: lease-id }
      { active: true }
    )
    
    ;; Link lease to landlord
    (map-set landlord-leases
      { landlord: landlord, lease-id: lease-id }
      { active: true }
    )
    
    ;; Link lease to property
    (map-set property-leases
      { property-id: property-id, lease-id: lease-id }
      { active: true }
    )
    
    ;; Update counters
    (var-set total-leases (+ (var-get total-leases) u1))
    (var-set active-lease-count (+ (var-get active-lease-count) u1))
    
    (ok lease-id)
  )
)

;; Update rent amount
(define-public (update-rent-amount (lease-id uint) (new-rent uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-authorized-for-lease tx-sender lease-id) err-unauthorized)
    (asserts! (is-lease-active lease-id) err-lease-terminated)
    (asserts! (is-valid-rent new-rent) err-invalid-value)
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease {
        rent-amount: new-rent,
        last-updated: current-time
      })
    )
    
    (ok true)
  )
)

;; Extend lease end date
(define-public (extend-lease (lease-id uint) (new-end-date uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-authorized-for-lease tx-sender lease-id) err-unauthorized)
    (asserts! (is-lease-active lease-id) err-lease-terminated)
    (asserts! (> new-end-date (get end-date lease)) err-invalid-value)
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease {
        end-date: new-end-date,
        last-updated: current-time
      })
    )
    
    (ok true)
  )
)

;; Terminate lease
(define-public (terminate-lease (lease-id uint) (reason (string-ascii 100)) (final-balance uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-authorized-for-lease tx-sender lease-id) err-unauthorized)
    (asserts! (is-lease-active lease-id) err-lease-terminated)
    
    ;; Update lease status
    (map-set leases
      { lease-id: lease-id }
      (merge lease {
        status: status-terminated,
        last-updated: current-time
      })
    )
    
    ;; Record termination details
    (map-set lease-terminations
      { lease-id: lease-id }
      {
        terminated-at: current-time,
        terminated-by: tx-sender,
        reason: reason,
        final-balance: final-balance
      }
    )
    
    ;; Update active leases counter
    (var-set active-lease-count (- (var-get active-lease-count) u1))
    
    (ok true)
  )
)

;; Renew lease with new terms
(define-public (renew-lease 
    (old-lease-id uint)
    (new-lease-id uint)
    (new-rent-amount uint)
    (new-end-date uint)
    (renewal-count uint))
  (let
    (
      (old-lease (unwrap! (map-get? leases { lease-id: old-lease-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-authorized-for-lease tx-sender old-lease-id) err-unauthorized)
    (asserts! (is-valid-rent new-rent-amount) err-invalid-value)
    
    ;; Mark old lease as renewed
    (map-set leases
      { lease-id: old-lease-id }
      (merge old-lease {
        status: status-renewed,
        last-updated: current-time
      })
    )
    
    ;; Record renewal
    (map-set lease-renewals
      { lease-id: new-lease-id, renewal-count: renewal-count }
      {
        previous-lease-id: old-lease-id,
        renewed-at: current-time,
        new-rent-amount: new-rent-amount,
        new-end-date: new-end-date
      }
    )
    
    (ok true)
  )
)

;; Grant property manager authorization
(define-public (authorize-property-manager (manager principal) (property-id uint))
  (let
    (
      (current-time stacks-block-height)
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set property-managers
      { manager: manager, property-id: property-id }
      { authorized: true, granted-at: current-time }
    )
    (ok true)
  )
)

;; Revoke property manager authorization
(define-public (revoke-property-manager (manager principal) (property-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete property-managers { manager: manager, property-id: property-id })
    (ok true)
  )
)

;; Read-Only Functions

;; Get lease details
(define-read-only (get-lease-details (lease-id uint))
  (ok (map-get? leases { lease-id: lease-id }))
)

;; Get lease landlord
(define-read-only (get-lease-landlord (lease-id uint))
  (ok (get landlord (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found)))
)

;; Get lease tenant
(define-read-only (get-lease-tenant (lease-id uint))
  (ok (get tenant (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found)))
)

;; Get lease rent amount
(define-read-only (get-rent-amount (lease-id uint))
  (ok (get rent-amount (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found)))
)

;; Get lease status
(define-read-only (get-lease-status (lease-id uint))
  (ok (get status (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found)))
)

;; Get lease property ID
(define-read-only (get-lease-property (lease-id uint))
  (ok (get property-id (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found)))
)

;; Check if tenant has active lease
(define-read-only (tenant-has-lease (tenant principal) (lease-id uint))
  (ok (default-to false (get active (map-get? tenant-leases { tenant: tenant, lease-id: lease-id }))))
)

;; Check if landlord owns lease
(define-read-only (landlord-owns-lease (landlord principal) (lease-id uint))
  (ok (default-to false (get active (map-get? landlord-leases { landlord: landlord, lease-id: lease-id }))))
)

;; Get total leases
(define-read-only (get-total-leases)
  (ok (var-get total-leases))
)

;; Get active lease count
(define-read-only (get-active-lease-count)
  (ok (var-get active-lease-count))
)

;; Get lease termination details
(define-read-only (get-termination-details (lease-id uint))
  (ok (map-get? lease-terminations { lease-id: lease-id }))
)

;; Get lease renewal info
(define-read-only (get-renewal-info (lease-id uint) (renewal-count uint))
  (ok (map-get? lease-renewals { lease-id: lease-id, renewal-count: renewal-count }))
)

;; Check if manager is authorized for property
(define-read-only (is-manager-authorized (manager principal) (property-id uint))
  (ok (default-to false (get authorized (map-get? property-managers { manager: manager, property-id: property-id }))))
)

;; Get lease dates
(define-read-only (get-lease-dates (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease-data
      (ok { start-date: (get start-date lease-data), end-date: (get end-date lease-data) })
    err-not-found
  )
)

;; Get lease payment details
(define-read-only (get-payment-details (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease-data
      (ok { 
        rent-amount: (get rent-amount lease-data),
        payment-day: (get payment-day lease-data),
        grace-period-days: (get grace-period-days lease-data)
      })
    err-not-found
  )
)

