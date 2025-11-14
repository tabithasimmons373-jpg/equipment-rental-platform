;; Equipment Rental Marketplace Smart Contract
;; A decentralized platform for renting construction and farming equipment with escrow protection

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-duration (err u106))
(define-constant err-equipment-unavailable (err u107))
(define-constant err-rental-active (err u108))
(define-constant err-invalid-timestamp (err u109))
(define-constant err-already-completed (err u110))

;; Platform fee percentage (5%)
(define-constant platform-fee-percent u5)

;; Security deposit percentage (10%)
(define-constant security-deposit-percent u10)

;; Data Variables
(define-data-var equipment-id-nonce uint u0)
(define-data-var rental-id-nonce uint u0)
(define-data-var total-platform-revenue uint u0)

;; Equipment listing data structure
(define-map equipment-listings
  { equipment-id: uint }
  {
    owner: principal,
    equipment-type: (string-ascii 50),
    model: (string-ascii 50),
    hourly-rate: uint,
    daily-rate: uint,
    is-available: bool,
    total-rentals: uint,
    created-at: uint
  }
)

;; Rental agreement data structure
(define-map rental-agreements
  { rental-id: uint }
  {
    equipment-id: uint,
    renter: principal,
    owner: principal,
    start-time: uint,
    end-time: uint,
    rental-amount: uint,
    security-deposit: uint,
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint)
  }
)

;; Escrow balances for active rentals
(define-map escrow-balances
  { rental-id: uint }
  { amount: uint }
)

;; Owner revenue tracking
(define-map owner-revenues
  { owner: principal }
  { total-earned: uint, total-rentals: uint }
)

;; Equipment availability index
(define-map equipment-by-owner
  { owner: principal, index: uint }
  { equipment-id: uint }
)

(define-map owner-equipment-count
  { owner: principal }
  { count: uint }
)

;; Private helper functions

;; Calculate platform fee from rental amount
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-percent) u100)
)

;; Calculate security deposit from rental amount
(define-private (calculate-security-deposit (amount uint))
  (/ (* amount security-deposit-percent) u100)
)

;; Calculate rental duration in hours
(define-private (calculate-duration-hours (start-time uint) (end-time uint))
  (/ (- end-time start-time) u3600)
)

;; Calculate rental duration in days
(define-private (calculate-duration-days (start-time uint) (end-time uint))
  (/ (- end-time start-time) u86400)
)

;; Validate rental timestamps
(define-private (validate-rental-period (start-time uint) (end-time uint))
  (and 
    (> end-time start-time)
    (>= start-time stacks-block-height)
  )
)

;; Update owner equipment count
(define-private (increment-owner-equipment-count (owner principal))
  (let (
    (current-count (default-to { count: u0 } 
      (map-get? owner-equipment-count { owner: owner })))
  )
    (map-set owner-equipment-count
      { owner: owner }
      { count: (+ (get count current-count) u1) }
    )
  )
)

;; Public functions

;; List new equipment for rent
(define-public (list-equipment 
  (equipment-type (string-ascii 50))
  (model (string-ascii 50))
  (hourly-rate uint)
  (daily-rate uint)
)
  (let (
    (new-equipment-id (+ (var-get equipment-id-nonce) u1))
    (owner tx-sender)
  )
    (asserts! (> hourly-rate u0) err-invalid-status)
    (asserts! (> daily-rate u0) err-invalid-status)
    
    (map-set equipment-listings
      { equipment-id: new-equipment-id }
      {
        owner: owner,
        equipment-type: equipment-type,
        model: model,
        hourly-rate: hourly-rate,
        daily-rate: daily-rate,
        is-available: true,
        total-rentals: u0,
        created-at: stacks-block-height
      }
    )
    
    (increment-owner-equipment-count owner)
    (var-set equipment-id-nonce new-equipment-id)
    (ok new-equipment-id)
  )
)

;; Update equipment availability status
(define-public (update-equipment-status (equipment-id uint) (is-available bool))
  (let (
    (equipment (unwrap! (map-get? equipment-listings { equipment-id: equipment-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner equipment)) err-unauthorized)
    
    (map-set equipment-listings
      { equipment-id: equipment-id }
      (merge equipment { is-available: is-available })
    )
    (ok true)
  )
)

;; Update equipment pricing
(define-public (update-equipment-pricing 
  (equipment-id uint)
  (new-hourly-rate uint)
  (new-daily-rate uint)
)
  (let (
    (equipment (unwrap! (map-get? equipment-listings { equipment-id: equipment-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner equipment)) err-unauthorized)
    (asserts! (> new-hourly-rate u0) err-invalid-status)
    (asserts! (> new-daily-rate u0) err-invalid-status)
    
    (map-set equipment-listings
      { equipment-id: equipment-id }
      (merge equipment { 
        hourly-rate: new-hourly-rate,
        daily-rate: new-daily-rate 
      })
    )
    (ok true)
  )
)

;; Create rental agreement with escrow
(define-public (create-rental-agreement
  (equipment-id uint)
  (start-time uint)
  (end-time uint)
  (is-hourly bool)
)
  (let (
    (equipment (unwrap! (map-get? equipment-listings { equipment-id: equipment-id }) err-not-found))
    (new-rental-id (+ (var-get rental-id-nonce) u1))
    (duration (if is-hourly 
      (calculate-duration-hours start-time end-time)
      (calculate-duration-days start-time end-time)
    ))
    (rate (if is-hourly (get hourly-rate equipment) (get daily-rate equipment)))
    (rental-amount (* duration rate))
    (security-deposit (calculate-security-deposit rental-amount))
    (total-payment (+ rental-amount security-deposit))
  )
    ;; Validations
    (asserts! (get is-available equipment) err-equipment-unavailable)
    (asserts! (validate-rental-period start-time end-time) err-invalid-timestamp)
    (asserts! (> duration u0) err-invalid-duration)
    (asserts! (not (is-eq tx-sender (get owner equipment))) err-unauthorized)
    
    ;; Transfer funds to escrow
    (try! (stx-transfer? total-payment tx-sender (as-contract tx-sender)))
    
    ;; Create rental agreement
    (map-set rental-agreements
      { rental-id: new-rental-id }
      {
        equipment-id: equipment-id,
        renter: tx-sender,
        owner: (get owner equipment),
        start-time: start-time,
        end-time: end-time,
        rental-amount: rental-amount,
        security-deposit: security-deposit,
        status: "active",
        created-at: stacks-block-height,
        completed-at: none
      }
    )
    
    ;; Set escrow balance
    (map-set escrow-balances
      { rental-id: new-rental-id }
      { amount: total-payment }
    )
    
    ;; Update equipment rental count
    (map-set equipment-listings
      { equipment-id: equipment-id }
      (merge equipment { 
        total-rentals: (+ (get total-rentals equipment) u1),
        is-available: false
      })
    )
    
    (var-set rental-id-nonce new-rental-id)
    (ok new-rental-id)
  )
)

;; Confirm equipment return and release escrow
(define-public (confirm-equipment-return (rental-id uint) (equipment-condition-ok bool))
  (let (
    (rental (unwrap! (map-get? rental-agreements { rental-id: rental-id }) err-not-found))
    (escrow (unwrap! (map-get? escrow-balances { rental-id: rental-id }) err-not-found))
    (platform-fee (calculate-platform-fee (get rental-amount rental)))
    (owner-payment (- (get rental-amount rental) platform-fee))
    (refund-amount (if equipment-condition-ok (get security-deposit rental) u0))
  )
    ;; Only owner can confirm return
    (asserts! (is-eq tx-sender (get owner rental)) err-unauthorized)
    (asserts! (is-eq (get status rental) "active") err-invalid-status)
    
    ;; Release payment to owner
    (try! (as-contract (stx-transfer? owner-payment tx-sender (get owner rental))))
    
    ;; Refund security deposit if equipment is in good condition
    (if equipment-condition-ok
      (try! (as-contract (stx-transfer? refund-amount tx-sender (get renter rental))))
      true
    )
    
    ;; Update platform revenue
    (var-set total-platform-revenue (+ (var-get total-platform-revenue) platform-fee))
    
    ;; Update owner revenue tracking
    (let (
      (current-revenue (default-to { total-earned: u0, total-rentals: u0 }
        (map-get? owner-revenues { owner: (get owner rental) })))
    )
      (map-set owner-revenues
        { owner: (get owner rental) }
        {
          total-earned: (+ (get total-earned current-revenue) owner-payment),
          total-rentals: (+ (get total-rentals current-revenue) u1)
        }
      )
    )
    
    ;; Update rental status
    (map-set rental-agreements
      { rental-id: rental-id }
      (merge rental {
        status: "completed",
        completed-at: (some stacks-block-height)
      })
    )
    
    ;; Clear escrow
    (map-delete escrow-balances { rental-id: rental-id })
    
    ;; Make equipment available again
    (let (
      (equipment (unwrap! (map-get? equipment-listings { equipment-id: (get equipment-id rental) }) err-not-found))
    )
      (map-set equipment-listings
        { equipment-id: (get equipment-id rental) }
        (merge equipment { is-available: true })
      )
    )
    
    (ok true)
  )
)

;; Renter completes rental
(define-public (complete-rental (rental-id uint))
  (let (
    (rental (unwrap! (map-get? rental-agreements { rental-id: rental-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get renter rental)) err-unauthorized)
    (asserts! (is-eq (get status rental) "active") err-invalid-status)
    (asserts! (>= stacks-block-height (get end-time rental)) err-invalid-timestamp)
    
    (map-set rental-agreements
      { rental-id: rental-id }
      (merge rental { status: "pending-return" })
    )
    (ok true)
  )
)

;; Handle rental disputes
(define-public (dispute-rental (rental-id uint) (reason (string-ascii 200)))
  (let (
    (rental (unwrap! (map-get? rental-agreements { rental-id: rental-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get renter rental)) err-unauthorized)
    (asserts! (is-eq (get status rental) "active") err-invalid-status)
    
    (map-set rental-agreements
      { rental-id: rental-id }
      (merge rental { status: "disputed" })
    )
    (ok true)
  )
)

;; Resolve dispute (contract owner only)
(define-public (resolve-dispute 
  (rental-id uint)
  (refund-percentage uint)
)
  (let (
    (rental (unwrap! (map-get? rental-agreements { rental-id: rental-id }) err-not-found))
    (escrow (unwrap! (map-get? escrow-balances { rental-id: rental-id }) err-not-found))
    (total-amount (get amount escrow))
    (refund-amount (/ (* total-amount refund-percentage) u100))
    (owner-amount (- total-amount refund-amount))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status rental) "disputed") err-invalid-status)
    (asserts! (<= refund-percentage u100) err-invalid-status)
    
    ;; Refund renter
    (if (> refund-amount u0)
      (try! (as-contract (stx-transfer? refund-amount tx-sender (get renter rental))))
      true
    )
    
    ;; Pay owner
    (if (> owner-amount u0)
      (try! (as-contract (stx-transfer? owner-amount tx-sender (get owner rental))))
      true
    )
    
    ;; Update rental status
    (map-set rental-agreements
      { rental-id: rental-id }
      (merge rental {
        status: "resolved",
        completed-at: (some stacks-block-height)
      })
    )
    
    ;; Clear escrow
    (map-delete escrow-balances { rental-id: rental-id })
    
    ;; Make equipment available again
    (let (
      (equipment (unwrap! (map-get? equipment-listings { equipment-id: (get equipment-id rental) }) err-not-found))
    )
      (map-set equipment-listings
        { equipment-id: (get equipment-id rental) }
        (merge equipment { is-available: true })
      )
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get equipment details
(define-read-only (get-equipment-details (equipment-id uint))
  (map-get? equipment-listings { equipment-id: equipment-id })
)

;; Get rental details
(define-read-only (get-rental-details (rental-id uint))
  (map-get? rental-agreements { rental-id: rental-id })
)

;; Get escrow balance for rental
(define-read-only (get-escrow-balance (rental-id uint))
  (map-get? escrow-balances { rental-id: rental-id })
)

;; Get owner revenue stats
(define-read-only (get-owner-revenue (owner principal))
  (map-get? owner-revenues { owner: owner })
)

;; Calculate total rental cost
(define-read-only (calculate-rental-cost
  (equipment-id uint)
  (start-time uint)
  (end-time uint)
  (is-hourly bool)
)
  (let (
    (equipment (unwrap! (map-get? equipment-listings { equipment-id: equipment-id }) err-not-found))
    (duration (if is-hourly 
      (calculate-duration-hours start-time end-time)
      (calculate-duration-days start-time end-time)
    ))
    (rate (if is-hourly (get hourly-rate equipment) (get daily-rate equipment)))
    (rental-amount (* duration rate))
    (security-deposit (calculate-security-deposit rental-amount))
  )
    (ok {
      rental-amount: rental-amount,
      security-deposit: security-deposit,
      total-cost: (+ rental-amount security-deposit),
      duration: duration
    })
  )
)

;; Get current equipment ID nonce
(define-read-only (get-equipment-count)
  (ok (var-get equipment-id-nonce))
)

;; Get current rental ID nonce
(define-read-only (get-rental-count)
  (ok (var-get rental-id-nonce))
)

;; Get total platform revenue
(define-read-only (get-platform-revenue)
  (ok (var-get total-platform-revenue))
)

;; Check if equipment is available
(define-read-only (is-equipment-available (equipment-id uint))
  (match (map-get? equipment-listings { equipment-id: equipment-id })
    equipment (ok (get is-available equipment))
    err-not-found
  )
)

;; Get owner's equipment count
(define-read-only (get-owner-equipment-count (owner principal))
  (match (map-get? owner-equipment-count { owner: owner })
    record (ok (get count record))
    (ok u0)
  )
)

;; title: rental-marketplace
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

