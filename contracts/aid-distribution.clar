;; Aid Distribution Contract for Refugee Aid Wallets
;; Manages beneficiary registration, aid allocation, and distribution

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_BENEFICIARY_NOT_FOUND (err u101))
(define-constant ERR_BENEFICIARY_ALREADY_EXISTS (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_INVALID_AMOUNT (err u104))
(define-constant ERR_DISTRIBUTION_PAUSED (err u105))
(define-constant ERR_INVALID_STATUS (err u106))
(define-constant ERR_DISTRIBUTION_NOT_FOUND (err u107))
(define-constant ERR_ALREADY_DISTRIBUTED (err u108))
(define-constant ERR_INVALID_BENEFICIARY (err u109))

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var total-distributions uint u0)
(define-data-var total-beneficiaries uint u0)
(define-data-var emergency-fund uint u0)
(define-data-var minimum-distribution-amount uint u100000) ;; 0.1 STX in microSTX

;; Data Maps
;; Beneficiary information
(define-map beneficiaries principal {
    id: uint,
    status: (string-ascii 20),
    registration-date: uint,
    total-received: uint,
    last-distribution: uint,
    verification-level: uint,
    family-size: uint,
    location: (string-ascii 50)
})

;; Distribution records
(define-map distributions uint {
    beneficiary: principal,
    amount: uint,
    distribution-type: (string-ascii 30),
    timestamp: uint,
    distributor: principal,
    status: (string-ascii 20),
    notes: (string-ascii 100)
})

;; Admin permissions
(define-map admins principal bool)

;; Distribution types and their limits
(define-map distribution-limits (string-ascii 30) {
    max-amount: uint,
    cooldown-period: uint,
    requires-verification: bool
})

;; Monthly allocation tracking
(define-map monthly-allocations { beneficiary: principal, month: uint } uint)

;; Emergency fund contributors
(define-map emergency-contributors principal uint)

;; Initialize contract
(map-set admins CONTRACT_OWNER true)

;; Set up distribution types
(map-set distribution-limits "emergency-relief" {
    max-amount: u10000000, ;; 10 STX
    cooldown-period: u86400, ;; 1 day in seconds
    requires-verification: false
})

(map-set distribution-limits "monthly-stipend" {
    max-amount: u5000000, ;; 5 STX
    cooldown-period: u2592000, ;; 30 days in seconds
    requires-verification: true
})

(map-set distribution-limits "educational-support" {
    max-amount: u3000000, ;; 3 STX
    cooldown-period: u604800, ;; 7 days in seconds
    requires-verification: true
})

(map-set distribution-limits "healthcare-assistance" {
    max-amount: u8000000, ;; 8 STX
    cooldown-period: u259200, ;; 3 days in seconds
    requires-verification: true
})

;; Read-only functions
(define-read-only (get-beneficiary (beneficiary principal))
    (map-get? beneficiaries beneficiary))

(define-read-only (get-distribution (distribution-id uint))
    (map-get? distributions distribution-id))

(define-read-only (is-admin (user principal))
    (default-to false (map-get? admins user)))

(define-read-only (get-contract-stats)
    {
        total-distributions: (var-get total-distributions),
        total-beneficiaries: (var-get total-beneficiaries),
        emergency-fund: (var-get emergency-fund),
        contract-paused: (var-get contract-paused)
    })

(define-read-only (get-beneficiary-allocation (beneficiary principal) (month uint))
    (default-to u0 (map-get? monthly-allocations { beneficiary: beneficiary, month: month })))

(define-read-only (get-distribution-limits (dist-type (string-ascii 30)))
    (map-get? distribution-limits dist-type))

(define-read-only (calculate-monthly-allocation (family-size uint) (verification-level uint))
    (let (
        (base-amount u2000000) ;; 2 STX base
        (family-multiplier (if (> family-size u1) (* (- family-size u1) u500000) u0))
        (verification-bonus (* verification-level u200000))
    )
    (+ base-amount family-multiplier verification-bonus)))

;; Administrative functions
(define-public (add-admin (new-admin principal))
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (ok (map-set admins new-admin true))))

(define-public (remove-admin (admin principal))
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (not (is-eq admin CONTRACT_OWNER)) ERR_UNAUTHORIZED)
        (ok (map-delete admins admin))))

(define-public (pause-contract)
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (ok (var-set contract-paused true))))

(define-public (unpause-contract)
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (ok (var-set contract-paused false))))

(define-public (update-minimum-distribution (new-minimum uint))
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (ok (var-set minimum-distribution-amount new-minimum))))

;; Beneficiary management functions
(define-public (register-beneficiary 
    (beneficiary principal) 
    (family-size uint) 
    (location (string-ascii 50))
    (verification-level uint))
    (let (
        (beneficiary-id (+ (var-get total-beneficiaries) u1))
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (not (var-get contract-paused)) ERR_DISTRIBUTION_PAUSED)
        (asserts! (is-none (map-get? beneficiaries beneficiary)) ERR_BENEFICIARY_ALREADY_EXISTS)
        (asserts! (> family-size u0) ERR_INVALID_AMOUNT)
        
        (map-set beneficiaries beneficiary {
            id: beneficiary-id,
            status: "active",
            registration-date: stacks-block-height,
            total-received: u0,
            last-distribution: u0,
            verification-level: verification-level,
            family-size: family-size,
            location: location
        })
        
        (var-set total-beneficiaries beneficiary-id)
        (ok beneficiary-id))))

(define-public (update-beneficiary-status (beneficiary principal) (new-status (string-ascii 20)))
    (let (
        (beneficiary-data (unwrap! (map-get? beneficiaries beneficiary) ERR_BENEFICIARY_NOT_FOUND))
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        
        (map-set beneficiaries beneficiary 
            (merge beneficiary-data { status: new-status }))
        
        (ok true))))

(define-public (update-verification-level (beneficiary principal) (new-level uint))
    (let (
        (beneficiary-data (unwrap! (map-get? beneficiaries beneficiary) ERR_BENEFICIARY_NOT_FOUND))
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        
        (map-set beneficiaries beneficiary 
            (merge beneficiary-data { verification-level: new-level }))
        
        (ok true))))

;; Distribution functions
(define-public (distribute-aid 
    (beneficiary principal) 
    (amount uint) 
    (distribution-type (string-ascii 30))
    (notes (string-ascii 100)))
    (let (
        (beneficiary-data (unwrap! (map-get? beneficiaries beneficiary) ERR_BENEFICIARY_NOT_FOUND))
        (distribution-id (+ (var-get total-distributions) u1))
        (dist-limits (unwrap! (get-distribution-limits distribution-type) ERR_INVALID_STATUS))
        (current-time stacks-block-height)
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (not (var-get contract-paused)) ERR_DISTRIBUTION_PAUSED)
        (asserts! (is-eq (get status beneficiary-data) "active") ERR_INVALID_STATUS)
        (asserts! (>= amount (var-get minimum-distribution-amount)) ERR_INVALID_AMOUNT)
        (asserts! (<= amount (get max-amount dist-limits)) ERR_INVALID_AMOUNT)
        
        ;; Check cooldown period
        (asserts! (>= (- current-time (get last-distribution beneficiary-data)) 
                     (get cooldown-period dist-limits)) ERR_ALREADY_DISTRIBUTED)
        
        ;; Verify funds are available
        (asserts! (>= (stx-get-balance (as-contract tx-sender)) amount) ERR_INSUFFICIENT_FUNDS)
        
        ;; Transfer funds to beneficiary
        (try! (as-contract (stx-transfer? amount tx-sender beneficiary)))
        
        ;; Record the distribution
        (map-set distributions distribution-id {
            beneficiary: beneficiary,
            amount: amount,
            distribution-type: distribution-type,
            timestamp: current-time,
            distributor: tx-sender,
            status: "completed",
            notes: notes
        })
        
        ;; Update beneficiary data
        (map-set beneficiaries beneficiary 
            (merge beneficiary-data {
                total-received: (+ (get total-received beneficiary-data) amount),
                last-distribution: current-time
            }))
        
        (var-set total-distributions distribution-id)
        (ok distribution-id))))

(define-public (emergency-distribution (beneficiary principal) (amount uint) (notes (string-ascii 100)))
    (let (
        (beneficiary-data (unwrap! (map-get? beneficiaries beneficiary) ERR_BENEFICIARY_NOT_FOUND))
        (current-emergency-fund (var-get emergency-fund))
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (not (var-get contract-paused)) ERR_DISTRIBUTION_PAUSED)
        (asserts! (>= current-emergency-fund amount) ERR_INSUFFICIENT_FUNDS)
        (asserts! (>= amount (var-get minimum-distribution-amount)) ERR_INVALID_AMOUNT)
        
        ;; Use emergency fund
        (var-set emergency-fund (- current-emergency-fund amount))
        
        ;; Execute distribution
        (try! (distribute-aid beneficiary amount "emergency-relief" notes))
        
        (ok true))))

;; Fund management functions
(define-public (contribute-to-contract)
    (let (
        (amount (stx-get-balance tx-sender))
    )
    (begin
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (ok amount))))

(define-public (contribute-to-emergency-fund (amount uint))
    (let (
        (current-contribution (default-to u0 (map-get? emergency-contributors tx-sender)))
    )
    (begin
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= (stx-get-balance tx-sender) amount) ERR_INSUFFICIENT_FUNDS)
        
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (var-set emergency-fund (+ (var-get emergency-fund) amount))
        (map-set emergency-contributors tx-sender (+ current-contribution amount))
        
        (ok amount))))

(define-public (withdraw-funds (amount uint) (recipient principal))
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (>= (stx-get-balance (as-contract tx-sender)) amount) ERR_INSUFFICIENT_FUNDS)
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (ok amount)))


