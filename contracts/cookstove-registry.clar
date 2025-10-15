;; title: cookstove-registry
;; version:
;; summary:
;; description:
;; StoveFi Cookstove Registry Contract
;; Manages cookstove model registration, ownership tracking, and usage verification

;; ===== CONSTANTS =====
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_STOVE_MODEL (err u101))
(define-constant ERR_STOVE_ALREADY_REGISTERED (err u102))
(define-constant ERR_STOVE_NOT_FOUND (err u103))
(define-constant ERR_ALREADY_OWNER (err u104))
(define-constant ERR_INVALID_EFFICIENCY (err u105))
(define-constant ERR_INVALID_SUBSIDY (err u106))
(define-constant ERR_MANUFACTURER_NOT_WHITELISTED (err u107))
(define-constant ERR_USAGE_TOO_RECENT (err u108))
(define-constant ERR_INVALID_USAGE_AMOUNT (err u109))

;; ===== DATA VARIABLES =====
(define-data-var stove-model-counter uint u0)
(define-data-var ownership-counter uint u0)
(define-data-var total-registered-stoves uint u0)
(define-data-var total-carbon-saved uint u0)

;; ===== DATA MAPS =====

;; Stove model information
(define-map stove-models
  uint ;; stove-id
  {
    name: (string-ascii 50),
    manufacturer: principal,
    efficiency-rating: uint, ;; 1-5 stars
    base-subsidy: uint,      ;; Base STOVE tokens awarded
    carbon-per-year: uint,   ;; CO2 saved per year in grams
    is-active: bool,
    created-at: uint
  }
)

;; Whitelisted manufacturers
(define-map whitelisted-manufacturers
  principal
  {
    name: (string-ascii 100),
    certified-at: uint,
    is-active: bool,
    total-models: uint
  }
)

;; Stove ownership records
(define-map stove-ownership
  uint ;; ownership-id
  {
    stove-model-id: uint,
    owner: principal,
    purchase-proof: (string-ascii 100),
    registered-at: uint,
    last-usage-report: uint,
    total-usage-hours: uint,
    carbon-credits-earned: uint,
    is-active: bool
  }
)

;; User's stove ownership lookup
(define-map user-stoves
  principal
  (list 10 uint) ;; List of ownership-ids
)

;; Usage reports
(define-map usage-reports
  { ownership-id: uint, report-date: uint }
  {
    usage-hours: uint,
    fuel-saved: uint,
    carbon-reduced: uint,
    verification-method: (string-ascii 20), ;; "sensor", "manual", "photo"
    reporter: principal
  }
)

;; ===== PUBLIC FUNCTIONS =====

;; Whitelist a manufacturer (admin only)
(define-public (whitelist-manufacturer (manufacturer principal) (name (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set whitelisted-manufacturers
      manufacturer
      {
        name: name,
        certified-at: stacks-block-height,
        is-active: true,
        total-models: u0
      }
    )
    (ok true)
  )
)

;; Register a new stove model (whitelisted manufacturers only)
(define-public (register-stove-model 
  (name (string-ascii 50))
  (efficiency-rating uint)
  (base-subsidy uint)
  (carbon-per-year uint)
)
  (let
    (
      (new-id (+ (var-get stove-model-counter) u1))
      (manufacturer-data (map-get? whitelisted-manufacturers tx-sender))
    )
    (asserts! (is-some manufacturer-data) ERR_MANUFACTURER_NOT_WHITELISTED)
    (asserts! (and (>= efficiency-rating u1) (<= efficiency-rating u5)) ERR_INVALID_EFFICIENCY)
    (asserts! (> base-subsidy u0) ERR_INVALID_SUBSIDY)
    
    ;; Update manufacturer model count
    (map-set whitelisted-manufacturers
      tx-sender
      (merge (unwrap-panic manufacturer-data)
        { total-models: (+ (get total-models (unwrap-panic manufacturer-data)) u1) }
      )
    )
    
    ;; Register the stove model
    (map-set stove-models
      new-id
      {
        name: name,
        manufacturer: tx-sender,
        efficiency-rating: efficiency-rating,
        base-subsidy: base-subsidy,
        carbon-per-year: carbon-per-year,
        is-active: true,
        created-at: stacks-block-height
      }
    )
    
    (var-set stove-model-counter new-id)
    (ok new-id)
  )
)

;; Register stove ownership
(define-public (register-ownership 
  (stove-model-id uint)
  (purchase-proof (string-ascii 100))
)
  (let
    (
      (new-ownership-id (+ (var-get ownership-counter) u1))
      (stove-data (map-get? stove-models stove-model-id))
      (user-stove-list (default-to (list) (map-get? user-stoves tx-sender)))
    )
    (asserts! (is-some stove-data) ERR_STOVE_NOT_FOUND)
    (asserts! (get is-active (unwrap-panic stove-data)) ERR_INVALID_STOVE_MODEL)
    
    ;; Register ownership
    (map-set stove-ownership
      new-ownership-id
      {
        stove-model-id: stove-model-id,
        owner: tx-sender,
        purchase-proof: purchase-proof,
        registered-at: stacks-block-height,
        last-usage-report: u0,
        total-usage-hours: u0,
        carbon-credits-earned: u0,
        is-active: true
      }
    )
    
    ;; Update user's stove list
    (map-set user-stoves
      tx-sender
      (unwrap-panic (as-max-len? (append user-stove-list new-ownership-id) u10))
    )
    
    (var-set ownership-counter new-ownership-id)
    (var-set total-registered-stoves (+ (var-get total-registered-stoves) u1))
    (ok new-ownership-id)
  )
)

;; Report stove usage
(define-public (report-usage
  (ownership-id uint)
  (usage-hours uint)
  (fuel-saved uint)
  (verification-method (string-ascii 20))
)
  (let
    (
      (ownership-data (map-get? stove-ownership ownership-id))
      (stove-data (map-get? stove-models (get stove-model-id (unwrap-panic ownership-data))))
      (current-block stacks-block-height)
      (carbon-reduced (* usage-hours (/ (get carbon-per-year (unwrap-panic stove-data)) (* u365 u24)))) ;; Hourly carbon reduction
    )
    (asserts! (is-some ownership-data) ERR_STOVE_NOT_FOUND)
    (asserts! (is-eq tx-sender (get owner (unwrap-panic ownership-data))) ERR_UNAUTHORIZED)
    (asserts! (> usage-hours u0) ERR_INVALID_USAGE_AMOUNT)
    (asserts! (>= current-block (+ (get last-usage-report (unwrap-panic ownership-data)) u144)) ERR_USAGE_TOO_RECENT) ;; 1 day minimum
    
    ;; Record usage report
    (map-set usage-reports
      { ownership-id: ownership-id, report-date: current-block }
      {
        usage-hours: usage-hours,
        fuel-saved: fuel-saved,
        carbon-reduced: carbon-reduced,
        verification-method: verification-method,
        reporter: tx-sender
      }
    )
    
    ;; Update ownership record
    (map-set stove-ownership
      ownership-id
      (merge (unwrap-panic ownership-data)
        {
          last-usage-report: current-block,
          total-usage-hours: (+ (get total-usage-hours (unwrap-panic ownership-data)) usage-hours),
          carbon-credits-earned: (+ (get carbon-credits-earned (unwrap-panic ownership-data)) carbon-reduced)
        }
      )
    )
    
    (var-set total-carbon-saved (+ (var-get total-carbon-saved) carbon-reduced))
    (ok carbon-reduced)
  )
)

;; Transfer stove ownership
(define-public (transfer-ownership (ownership-id uint) (new-owner principal))
  (let
    (
      (ownership-data (map-get? stove-ownership ownership-id))
      (new-owner-stoves (default-to (list) (map-get? user-stoves new-owner)))
    )
    (asserts! (is-some ownership-data) ERR_STOVE_NOT_FOUND)
    (asserts! (is-eq tx-sender (get owner (unwrap-panic ownership-data))) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq tx-sender new-owner)) ERR_ALREADY_OWNER)
    
    ;; Update ownership record
    (map-set stove-ownership
      ownership-id
      (merge (unwrap-panic ownership-data) { owner: new-owner })
    )
    
    ;; Add to new owner's list (simplified approach - not removing from old owner to avoid filter complexity)
    (map-set user-stoves
      new-owner
      (unwrap-panic (as-max-len? (append new-owner-stoves ownership-id) u10))
    )
    
    (ok true)
  )
)

;; Deactivate stove model (admin only)
(define-public (deactivate-stove-model (stove-id uint))
  (let
    (
      (stove-data (map-get? stove-models stove-id))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-some stove-data) ERR_STOVE_NOT_FOUND)
    
    (map-set stove-models
      stove-id
      (merge (unwrap-panic stove-data) { is-active: false })
    )
    (ok true)
  )
)

;; ===== READ-ONLY FUNCTIONS =====

;; Get stove model information
(define-read-only (get-stove-model (stove-id uint))
  (map-get? stove-models stove-id)
)

;; Get ownership information
(define-read-only (get-ownership (ownership-id uint))
  (map-get? stove-ownership ownership-id)
)

;; Get user's stoves
(define-read-only (get-user-stoves (user principal))
  (default-to (list) (map-get? user-stoves user))
)

;; Get manufacturer information
(define-read-only (get-manufacturer (manufacturer principal))
  (map-get? whitelisted-manufacturers manufacturer)
)

;; Get usage report
(define-read-only (get-usage-report (ownership-id uint) (report-date uint))
  (map-get? usage-reports { ownership-id: ownership-id, report-date: report-date })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-stove-models: (var-get stove-model-counter),
    total-registered-stoves: (var-get total-registered-stoves),
    total-ownerships: (var-get ownership-counter),
    total-carbon-saved: (var-get total-carbon-saved)
  }
)

;; Check if manufacturer is whitelisted
(define-read-only (is-whitelisted-manufacturer (manufacturer principal))
  (match (map-get? whitelisted-manufacturers manufacturer)
    manufacturer-data (get is-active manufacturer-data)
    false
  )
)

;; Calculate potential subsidy for a stove model
(define-read-only (calculate-registration-subsidy (stove-id uint))
  (match (map-get? stove-models stove-id)
    stove-data 
    (let
      (
        (base (get base-subsidy stove-data))
        (efficiency (get efficiency-rating stove-data))
        (multiplier (if (>= efficiency u4) u15 u10)) ;; 1.5x for 4-5 stars, 1.0x for 1-3 stars
      )
      (some (/ (* base multiplier) u10))
    )
    none
  )
)

;; Get stove efficiency rating
(define-read-only (get-stove-efficiency (stove-id uint))
  (match (map-get? stove-models stove-id)
    stove-data (some (get efficiency-rating stove-data))
    none
  )
)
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

