;; Beneficiary Verification Contract for Refugee Aid Wallets
;; Handles identity verification, eligibility checks, and conditional release mechanisms

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_VERIFICATION_NOT_FOUND (err u201))
(define-constant ERR_VERIFICATION_ALREADY_EXISTS (err u202))
(define-constant ERR_INVALID_STATUS (err u203))
(define-constant ERR_INVALID_VERIFICATION_TYPE (err u204))
(define-constant ERR_INSUFFICIENT_DOCUMENTS (err u205))
(define-constant ERR_VERIFICATION_EXPIRED (err u206))
(define-constant ERR_APPEAL_NOT_FOUND (err u207))
(define-constant ERR_APPEAL_ALREADY_EXISTS (err u208))
(define-constant ERR_INVALID_APPEAL_STATUS (err u209))
(define-constant ERR_VERIFIER_NOT_AUTHORIZED (err u210))

;; Data Variables
(define-data-var verification-paused bool false)
(define-data-var total-verifications uint u0)
(define-data-var total-appeals uint u0)
(define-data-var verification-fee uint u50000) ;; 0.05 STX in microSTX
(define-data-var verification-validity-period uint u5184000) ;; 60 days in blocks

;; Data Maps
;; Verification records
(define-map verifications principal {
    verification-id: uint,
    status: (string-ascii 20),
    verification-type: (string-ascii 30),
    verification-date: uint,
    expiry-date: uint,
    verifier: principal,
    document-count: uint,
    verification-score: uint,
    notes: (string-ascii 200),
    last-updated: uint
})

;; Verification documents tracking
(define-map verification-documents { beneficiary: principal, doc-type: (string-ascii 30) } {
    document-hash: (buff 32),
    upload-date: uint,
    verified: bool,
    verifier: (optional principal)
})

;; Authorized verifiers
(define-map authorized-verifiers principal {
    active: bool,
    specialization: (string-ascii 50),
    verification-count: uint,
    authorization-date: uint,
    reputation-score: uint
})

;; Appeals system
(define-map verification-appeals uint {
    beneficiary: principal,
    original-verification-id: uint,
    appeal-reason: (string-ascii 200),
    appeal-date: uint,
    appeal-status: (string-ascii 20),
    reviewer: (optional principal),
    resolution-date: (optional uint),
    resolution-notes: (string-ascii 200)
})

;; Verification requirements by type
(define-map verification-requirements (string-ascii 30) {
    required-documents: (list 10 (string-ascii 30)),
    minimum-score: uint,
    validity-period: uint,
    requires-manual-review: bool
})

;; Admin permissions
(define-map admins principal bool)

;; Document types and their validation rules
(define-map document-validation-rules (string-ascii 30) {
    required: bool,
    max-age-days: uint,
    verification-weight: uint
})

;; Initialize contract
(map-set admins CONTRACT_OWNER true)

;; Set up verification requirements
(map-set verification-requirements "basic-identity" {
    required-documents: (list "passport" "birth-certificate" "refugee-card"),
    minimum-score: u70,
    validity-period: u2592000, ;; 30 days in blocks
    requires-manual-review: false
})

(map-set verification-requirements "family-verification" {
    required-documents: (list "family-registration" "marriage-certificate" "child-documents"),
    minimum-score: u80,
    validity-period: u5184000, ;; 60 days in blocks
    requires-manual-review: true
})

(map-set verification-requirements "address-verification" {
    required-documents: (list "residence-proof" "camp-registration" "local-authority-letter"),
    minimum-score: u60,
    validity-period: u1296000, ;; 15 days in blocks
    requires-manual-review: false
})

(map-set verification-requirements "medical-verification" {
    required-documents: (list "medical-records" "disability-certificate" "vaccination-records"),
    minimum-score: u75,
    validity-period: u2592000, ;; 30 days in blocks
    requires-manual-review: true
})

;; Set up document validation rules
(map-set document-validation-rules "passport" {
    required: true,
    max-age-days: u1095, ;; 3 years
    verification-weight: u30
})

(map-set document-validation-rules "refugee-card" {
    required: true,
    max-age-days: u365, ;; 1 year
    verification-weight: u25
})

(map-set document-validation-rules "birth-certificate" {
    required: true,
    max-age-days: u3650, ;; 10 years
    verification-weight: u20
})

(map-set document-validation-rules "family-registration" {
    required: false,
    max-age-days: u365, ;; 1 year
    verification-weight: u15
})

;; Read-only functions
(define-read-only (get-verification (beneficiary principal))
    (map-get? verifications beneficiary))

(define-read-only (get-verification-document (beneficiary principal) (doc-type (string-ascii 30)))
    (map-get? verification-documents { beneficiary: beneficiary, doc-type: doc-type }))

(define-read-only (is-admin (user principal))
    (default-to false (map-get? admins user)))

(define-read-only (is-authorized-verifier (verifier principal))
    (match (map-get? authorized-verifiers verifier)
        verification-data (get active verification-data)
        false))

(define-read-only (get-verification-requirements (verification-type (string-ascii 30)))
    (map-get? verification-requirements verification-type))

(define-read-only (get-document-validation-rules (doc-type (string-ascii 30)))
    (map-get? document-validation-rules doc-type))

(define-read-only (is-verification-valid (beneficiary principal))
    (match (get-verification beneficiary)
        verification-data 
        (let (
            (current-time stacks-block-height)
            (expiry (get expiry-date verification-data))
            (status (get status verification-data))
        )
        (and (is-eq status "verified") (< current-time expiry)))
        false))

(define-read-only (calculate-verification-score (beneficiary principal))
    (let (
        (passport-doc (get-verification-document beneficiary "passport"))
        (refugee-card-doc (get-verification-document beneficiary "refugee-card"))
        (birth-cert-doc (get-verification-document beneficiary "birth-certificate"))
        (base-score u0)
    )
    (+ base-score
       (if (and (is-some passport-doc) (get verified (unwrap-panic passport-doc))) u30 u0)
       (if (and (is-some refugee-card-doc) (get verified (unwrap-panic refugee-card-doc))) u25 u0)
       (if (and (is-some birth-cert-doc) (get verified (unwrap-panic birth-cert-doc))) u20 u0))))

(define-read-only (get-appeal (appeal-id uint))
    (map-get? verification-appeals appeal-id))

(define-read-only (get-verifier-info (verifier principal))
    (map-get? authorized-verifiers verifier))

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

(define-public (pause-verification)
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (ok (var-set verification-paused true))))

(define-public (unpause-verification)
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (ok (var-set verification-paused false))))

(define-public (update-verification-fee (new-fee uint))
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (ok (var-set verification-fee new-fee))))

;; Verifier management functions
(define-public (authorize-verifier (verifier principal) (specialization (string-ascii 50)))
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        
        (map-set authorized-verifiers verifier {
            active: true,
            specialization: specialization,
            verification-count: u0,
            authorization-date: stacks-block-height,
            reputation-score: u100
        })
        
        (ok true)))

(define-public (deauthorize-verifier (verifier principal))
    (let (
        (verifier-data (unwrap! (map-get? authorized-verifiers verifier) ERR_VERIFIER_NOT_AUTHORIZED))
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        
        (map-set authorized-verifiers verifier 
            (merge verifier-data { active: false }))
        
        (ok true))))

;; Document management functions
(define-public (submit-document 
    (beneficiary principal) 
    (doc-type (string-ascii 30)) 
    (document-hash (buff 32)))
    (begin
        (asserts! (not (var-get verification-paused)) ERR_VERIFICATION_EXPIRED)
        (asserts! (is-some (get-document-validation-rules doc-type)) ERR_INVALID_VERIFICATION_TYPE)
        
        (map-set verification-documents { beneficiary: beneficiary, doc-type: doc-type } {
            document-hash: document-hash,
            upload-date: stacks-block-height,
            verified: false,
            verifier: none
        })
        
        (ok true)))

(define-public (verify-document 
    (beneficiary principal) 
    (doc-type (string-ascii 30)) 
    (verification-result bool))
    (let (
        (doc-data (unwrap! (get-verification-document beneficiary doc-type) ERR_VERIFICATION_NOT_FOUND))
        (verifier-data (unwrap! (map-get? authorized-verifiers tx-sender) ERR_VERIFIER_NOT_AUTHORIZED))
    )
    (begin
        (asserts! (get active verifier-data) ERR_VERIFIER_NOT_AUTHORIZED)
        (asserts! (not (var-get verification-paused)) ERR_VERIFICATION_EXPIRED)
        
        (map-set verification-documents { beneficiary: beneficiary, doc-type: doc-type }
            (merge doc-data {
                verified: verification-result,
                verifier: (some tx-sender)
            }))
        
        ;; Update verifier stats
        (map-set authorized-verifiers tx-sender 
            (merge verifier-data {
                verification-count: (+ (get verification-count verifier-data) u1)
            }))
        
        (ok verification-result))))

;; Verification process functions
(define-public (initiate-verification 
    (beneficiary principal) 
    (verification-type (string-ascii 30)))
    (let (
        (verification-id (+ (var-get total-verifications) u1))
        (validity-period (var-get verification-validity-period))
        (current-time stacks-block-height)
    )
    (begin
        (asserts! (is-authorized-verifier tx-sender) ERR_VERIFIER_NOT_AUTHORIZED)
        (asserts! (not (var-get verification-paused)) ERR_VERIFICATION_EXPIRED)
        (asserts! (is-none (map-get? verifications beneficiary)) ERR_VERIFICATION_ALREADY_EXISTS)
        (asserts! (is-some (get-verification-requirements verification-type)) ERR_INVALID_VERIFICATION_TYPE)
        
        (map-set verifications beneficiary {
            verification-id: verification-id,
            status: "pending",
            verification-type: verification-type,
            verification-date: current-time,
            expiry-date: (+ current-time validity-period),
            verifier: tx-sender,
            document-count: u0,
            verification-score: u0,
            notes: "",
            last-updated: current-time
        })
        
        (var-set total-verifications verification-id)
        (ok verification-id))))

(define-public (complete-verification 
    (beneficiary principal) 
    (final-score uint) 
    (notes (string-ascii 200)))
    (let (
        (verification-data (unwrap! (map-get? verifications beneficiary) ERR_VERIFICATION_NOT_FOUND))
        (verification-type (get verification-type verification-data))
        (requirements (unwrap! (get-verification-requirements verification-type) ERR_INVALID_VERIFICATION_TYPE))
        (minimum-score (get minimum-score requirements))
        (final-status (if (>= final-score minimum-score) "verified" "rejected"))
    )
    (begin
        (asserts! (is-eq (get verifier verification-data) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status verification-data) "pending") ERR_INVALID_STATUS)
        
        (map-set verifications beneficiary 
            (merge verification-data {
                status: final-status,
                verification-score: final-score,
                notes: notes,
                last-updated: stacks-block-height
            }))
        
        (ok final-status))))

(define-public (update-verification-status 
    (beneficiary principal) 
    (new-status (string-ascii 20)) 
    (notes (string-ascii 200)))
    (let (
        (verification-data (unwrap! (map-get? verifications beneficiary) ERR_VERIFICATION_NOT_FOUND))
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        
        (map-set verifications beneficiary 
            (merge verification-data {
                status: new-status,
                notes: notes,
                last-updated: stacks-block-height
            }))
        
        (ok true))))

;; Appeals system functions
(define-public (submit-appeal 
    (beneficiary principal) 
    (appeal-reason (string-ascii 200)))
    (let (
        (verification-data (unwrap! (map-get? verifications beneficiary) ERR_VERIFICATION_NOT_FOUND))
        (appeal-id (+ (var-get total-appeals) u1))
    )
    (begin
        (asserts! (is-eq beneficiary tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status verification-data) "rejected") ERR_INVALID_STATUS)
        
        (map-set verification-appeals appeal-id {
            beneficiary: beneficiary,
            original-verification-id: (get verification-id verification-data),
            appeal-reason: appeal-reason,
            appeal-date: stacks-block-height,
            appeal-status: "pending",
            reviewer: none,
            resolution-date: none,
            resolution-notes: ""
        })
        
        (var-set total-appeals appeal-id)
        (ok appeal-id))))

(define-public (review-appeal 
    (appeal-id uint) 
    (decision (string-ascii 20)) 
    (resolution-notes (string-ascii 200)))
    (let (
        (appeal-data (unwrap! (map-get? verification-appeals appeal-id) ERR_APPEAL_NOT_FOUND))
    )
    (begin
        (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get appeal-status appeal-data) "pending") ERR_INVALID_APPEAL_STATUS)
        
        (map-set verification-appeals appeal-id 
            (merge appeal-data {
                appeal-status: decision,
                reviewer: (some tx-sender),
                resolution-date: (some stacks-block-height),
                resolution-notes: resolution-notes
            }))
        
        ;; If appeal is approved, update original verification
        (if (is-eq decision "approved")
            (try! (update-verification-status (get beneficiary appeal-data) "verified" "Appeal approved"))
            true)
        
        (ok decision))))

