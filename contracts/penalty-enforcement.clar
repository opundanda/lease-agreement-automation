;; title: penalty-enforcement
;; version: 1.0.0
;; summary: Automatically applies late fees or contract penalties
;; description: Automated penalty enforcement system for lease violations and late payments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-invalid-amount (err u402))
(define-constant err-unauthorized (err u403))
(define-constant err-already-applied (err u404))
(define-constant err-invalid-penalty-rate (err u405))
(define-constant err-within-grace-period (err u406))

;; Late fee rate (5% = 500 basis points)
(define-constant default-late-fee-rate u500)
(define-constant basis-points-divisor u10000)

;; Grace period default (5 days)
(define-constant default-grace-period u5)

;; Maximum penalty rate (25% = 2500 basis points)
(define-constant max-penalty-rate u2500)

;; Violation types
(define-constant violation-late-payment u1)
(define-constant violation-property-damage u2)
(define-constant violation-unauthorized-occupant u3)
(define-constant violation-noise-complaint u4)
(define-constant violation-other u5)

;; Data Variables
(define-data-var total-penalties-applied uint u0)
(define-data-var total-penalty-amount uint u0)
(define-data-var total-waivers-granted uint u0)
(define-data-var penalty-enforcer principal contract-owner)

;; Data Maps

;; Penalty records for leases
(define-map lease-penalties
  { lease-id: uint, penalty-id: uint }
  {
    amount: uint,
    violation-type: uint,
    applied-at: uint,
    applied-by: principal,
    reason: (string-ascii 200),
    waived: bool,
    paid: bool
  }
)

;; Penalty counter per lease
(define-map lease-penalty-count
  { lease-id: uint }
  { count: uint, total-amount: uint }
)

;; Late fee configuration per lease
(define-map late-fee-config
  { lease-id: uint }
  {
    rate: uint,
    grace-period-days: uint,
    last-payment-date: uint,
    next-due-date: uint
  }
)

;; Violation history
(define-map violation-history
  { lease-id: uint, violation-type: uint }
  {
    occurrence-count: uint,
    total-penalties: uint,
    first-occurrence: uint,
    last-occurrence: uint
  }
)

;; Authorized penalty enforcers
(define-map authorized-enforcers
  { enforcer: principal }
  { authorized: bool, granted-at: uint }
)

;; Payment tracking for penalties
(define-map penalty-payments
  { lease-id: uint, penalty-id: uint }
  {
    paid-amount: uint,
    paid-at: uint,
    paid-by: principal
  }
)

;; Waiver records
(define-map penalty-waivers
  { lease-id: uint, penalty-id: uint }
  {
    waived-at: uint,
    waived-by: principal,
    waiver-reason: (string-ascii 200)
  }
)

;; Private Functions

;; Calculate late fee based on rent amount and rate
(define-private (calculate-late-fee (rent-amount uint) (fee-rate uint))
  (/ (* rent-amount fee-rate) basis-points-divisor)
)

;; Validate penalty rate
(define-private (is-valid-penalty-rate (rate uint))
  (and (> rate u0) (<= rate max-penalty-rate))
)

;; Check if caller is authorized
(define-private (is-authorized (caller principal))
  (or 
    (is-eq caller contract-owner)
    (is-eq caller (var-get penalty-enforcer))
    (default-to false (get authorized (map-get? authorized-enforcers { enforcer: caller })))
  )
)

;; Check if within grace period
(define-private (is-within-grace-period (due-date uint) (current-date uint) (grace-days uint))
  (<= current-date (+ due-date (* grace-days u144))) ;; Assuming 144 blocks per day
)

;; Public Functions

;; Configure late fee settings for a lease
(define-public (configure-late-fees (lease-id uint) (fee-rate uint) (grace-days uint) (next-due uint))
  (begin
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-valid-penalty-rate fee-rate) err-invalid-penalty-rate)
    (asserts! (<= grace-days u30) err-invalid-amount)
    
    (map-set late-fee-config
      { lease-id: lease-id }
      {
        rate: fee-rate,
        grace-period-days: grace-days,
        last-payment-date: u0,
        next-due-date: next-due
      }
    )
    
    (ok true)
  )
)

;; Apply late fee for missed payment
(define-public (apply-late-fee (lease-id uint) (rent-amount uint))
  (let
    (
      (config (default-to 
        { rate: default-late-fee-rate, grace-period-days: default-grace-period, last-payment-date: u0, next-due-date: u0 }
        (map-get? late-fee-config { lease-id: lease-id })))
      (late-fee (calculate-late-fee rent-amount (get rate config)))
      (current-time stacks-block-height)
      (penalty-count (default-to { count: u0, total-amount: u0 } (map-get? lease-penalty-count { lease-id: lease-id })))
      (next-penalty-id (+ (get count penalty-count) u1))
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (> late-fee u0) err-invalid-amount)
    (asserts! (not (is-within-grace-period (get next-due-date config) current-time (get grace-period-days config))) err-within-grace-period)
    
    ;; Record penalty
    (map-set lease-penalties
      { lease-id: lease-id, penalty-id: next-penalty-id }
      {
        amount: late-fee,
        violation-type: violation-late-payment,
        applied-at: current-time,
        applied-by: tx-sender,
        reason: "Late rent payment",
        waived: false,
        paid: false
      }
    )
    
    ;; Update penalty count
    (map-set lease-penalty-count
      { lease-id: lease-id }
      {
        count: next-penalty-id,
        total-amount: (+ (get total-amount penalty-count) late-fee)
      }
    )
    
    ;; Update violation history
    (let
      ((history (default-to 
        { occurrence-count: u0, total-penalties: u0, first-occurrence: current-time, last-occurrence: current-time }
        (map-get? violation-history { lease-id: lease-id, violation-type: violation-late-payment }))))
      (map-set violation-history
        { lease-id: lease-id, violation-type: violation-late-payment }
        {
          occurrence-count: (+ (get occurrence-count history) u1),
          total-penalties: (+ (get total-penalties history) late-fee),
          first-occurrence: (get first-occurrence history),
          last-occurrence: current-time
        }
      )
    )
    
    ;; Update totals
    (var-set total-penalties-applied (+ (var-get total-penalties-applied) u1))
    (var-set total-penalty-amount (+ (var-get total-penalty-amount) late-fee))
    
    (ok { penalty-id: next-penalty-id, amount: late-fee })
  )
)

;; Apply custom penalty for lease violation
(define-public (apply-violation-penalty 
    (lease-id uint) 
    (violation-type uint) 
    (penalty-amount uint)
    (reason (string-ascii 200)))
  (let
    (
      (current-time stacks-block-height)
      (penalty-count (default-to { count: u0, total-amount: u0 } (map-get? lease-penalty-count { lease-id: lease-id })))
      (next-penalty-id (+ (get count penalty-count) u1))
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (> penalty-amount u0) err-invalid-amount)
    (asserts! (<= violation-type violation-other) err-invalid-amount)
    
    ;; Record penalty
    (map-set lease-penalties
      { lease-id: lease-id, penalty-id: next-penalty-id }
      {
        amount: penalty-amount,
        violation-type: violation-type,
        applied-at: current-time,
        applied-by: tx-sender,
        reason: reason,
        waived: false,
        paid: false
      }
    )
    
    ;; Update penalty count
    (map-set lease-penalty-count
      { lease-id: lease-id }
      {
        count: next-penalty-id,
        total-amount: (+ (get total-amount penalty-count) penalty-amount)
      }
    )
    
    ;; Update violation history
    (let
      ((history (default-to 
        { occurrence-count: u0, total-penalties: u0, first-occurrence: current-time, last-occurrence: current-time }
        (map-get? violation-history { lease-id: lease-id, violation-type: violation-type }))))
      (map-set violation-history
        { lease-id: lease-id, violation-type: violation-type }
        {
          occurrence-count: (+ (get occurrence-count history) u1),
          total-penalties: (+ (get total-penalties history) penalty-amount),
          first-occurrence: (get first-occurrence history),
          last-occurrence: current-time
        }
      )
    )
    
    ;; Update totals
    (var-set total-penalties-applied (+ (var-get total-penalties-applied) u1))
    (var-set total-penalty-amount (+ (var-get total-penalty-amount) penalty-amount))
    
    (ok { penalty-id: next-penalty-id, amount: penalty-amount })
  )
)

;; Waive a penalty
(define-public (waive-penalty (lease-id uint) (penalty-id uint) (waiver-reason (string-ascii 200)))
  (let
    (
      (penalty (unwrap! (map-get? lease-penalties { lease-id: lease-id, penalty-id: penalty-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (not (get waived penalty)) err-already-applied)
    (asserts! (not (get paid penalty)) err-already-applied)
    
    ;; Update penalty record
    (map-set lease-penalties
      { lease-id: lease-id, penalty-id: penalty-id }
      (merge penalty { waived: true })
    )
    
    ;; Record waiver
    (map-set penalty-waivers
      { lease-id: lease-id, penalty-id: penalty-id }
      {
        waived-at: current-time,
        waived-by: tx-sender,
        waiver-reason: waiver-reason
      }
    )
    
    (var-set total-waivers-granted (+ (var-get total-waivers-granted) u1))
    
    (ok true)
  )
)

;; Record penalty payment
(define-public (record-penalty-payment (lease-id uint) (penalty-id uint) (payment-amount uint))
  (let
    (
      (penalty (unwrap! (map-get? lease-penalties { lease-id: lease-id, penalty-id: penalty-id }) err-not-found))
      (current-time stacks-block-height)
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (not (get paid penalty)) err-already-applied)
    (asserts! (not (get waived penalty)) err-already-applied)
    (asserts! (>= payment-amount (get amount penalty)) err-invalid-amount)
    
    ;; Update penalty status
    (map-set lease-penalties
      { lease-id: lease-id, penalty-id: penalty-id }
      (merge penalty { paid: true })
    )
    
    ;; Record payment
    (map-set penalty-payments
      { lease-id: lease-id, penalty-id: penalty-id }
      {
        paid-amount: payment-amount,
        paid-at: current-time,
        paid-by: tx-sender
      }
    )
    
    (ok true)
  )
)

;; Authorize penalty enforcer
(define-public (authorize-enforcer (enforcer principal))
  (let
    ((current-time stacks-block-height))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-enforcers
      { enforcer: enforcer }
      { authorized: true, granted-at: current-time }
    )
    (ok true)
  )
)

;; Revoke enforcer authorization
(define-public (revoke-enforcer (enforcer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-enforcers { enforcer: enforcer })
    (ok true)
  )
)

;; Update next payment due date
(define-public (update-due-date (lease-id uint) (new-due-date uint))
  (let
    ((config (unwrap! (map-get? late-fee-config { lease-id: lease-id }) err-not-found)))
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (map-set late-fee-config
      { lease-id: lease-id }
      (merge config { next-due-date: new-due-date, last-payment-date: stacks-block-height })
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get penalty details
(define-read-only (get-penalty-details (lease-id uint) (penalty-id uint))
  (ok (map-get? lease-penalties { lease-id: lease-id, penalty-id: penalty-id }))
)

;; Get lease penalty summary
(define-read-only (get-lease-penalty-summary (lease-id uint))
  (ok (map-get? lease-penalty-count { lease-id: lease-id }))
)

;; Get late fee configuration
(define-read-only (get-late-fee-config (lease-id uint))
  (ok (map-get? late-fee-config { lease-id: lease-id }))
)

;; Get violation history
(define-read-only (get-violation-history (lease-id uint) (violation-type uint))
  (ok (map-get? violation-history { lease-id: lease-id, violation-type: violation-type }))
)

;; Calculate late fee for given rent
(define-read-only (calculate-late-fee-amount (rent-amount uint) (fee-rate uint))
  (ok (calculate-late-fee rent-amount fee-rate))
)

;; Get total penalties applied
(define-read-only (get-total-penalties-applied)
  (ok (var-get total-penalties-applied))
)

;; Get total penalty amount
(define-read-only (get-total-penalty-amount)
  (ok (var-get total-penalty-amount))
)

;; Get total waivers granted
(define-read-only (get-total-waivers-granted)
  (ok (var-get total-waivers-granted))
)

;; Get penalty payment record
(define-read-only (get-penalty-payment (lease-id uint) (penalty-id uint))
  (ok (map-get? penalty-payments { lease-id: lease-id, penalty-id: penalty-id }))
)

;; Get waiver details
(define-read-only (get-waiver-details (lease-id uint) (penalty-id uint))
  (ok (map-get? penalty-waivers { lease-id: lease-id, penalty-id: penalty-id }))
)

;; Check if enforcer is authorized
(define-read-only (is-enforcer-authorized (enforcer principal))
  (ok (is-authorized enforcer))
)
