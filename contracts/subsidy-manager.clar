;; title: subsidy-manager
;; version:
;; summary:
;; description:
;; StoveFi Subsidy Manager Contract
;; Manages token distribution, subsidies, and carbon credit rewards

;; ===== CONSTANTS =====
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_INSUFFICIENT_BALANCE (err u201))
(define-constant ERR_ALREADY_CLAIMED (err u202))
(define-constant ERR_INVALID_AMOUNT (err u203))
(define-constant ERR_STOVE_NOT_FOUND (err u204))
(define-constant ERR_CLAIM_TOO_RECENT (err u205))
(define-constant ERR_INVALID_MULTIPLIER (err u206))
(define-constant ERR_CONTRACT_PAUSED (err u207))
(define-constant ERR_INVALID_PENALTY (err u208))

;; Token constants
(define-constant STOVE_DECIMALS u6)
(define-constant CARBON_DECIMALS u6)
(define-constant MAX_SUPPLY u100000000000000) ;; 100M STOVE tokens
(define-constant CARBON_MAX_SUPPLY u50000000000000) ;; 50M Carbon Credit tokens

;; Timing constants
(define-constant BLOCKS_PER_DAY u144)
(define-constant BLOCKS_PER_WEEK (* BLOCKS_PER_DAY u7))
(define-constant BLOCKS_PER_MONTH (* BLOCKS_PER_DAY u30))
(define-constant MIN_CLAIM_INTERVAL BLOCKS_PER_WEEK)

;; ===== DATA VARIABLES =====
(define-data-var contract-paused bool false)
(define-data-var total-stove-supply uint u0)
(define-data-var total-carbon-supply uint u0)
(define-data-var total-subsidies-distributed uint u0)
(define-data-var total-usage-rewards-distributed uint u0)
(define-data-var base-usage-reward uint u100000) ;; 0.1 STOVE per hour
(define-data-var treasury-balance uint u0)

;; Geographic multipliers (stored as percentage, e.g., 120 = 1.2x)
(define-data-var default-geo-multiplier uint u100)

;; ===== DATA MAPS =====

;; STOVE token balances
(define-map stove-balances
  principal
  uint
)

;; Carbon credit balances
(define-map carbon-balances
  principal
  uint
)

;; Registration subsidy claims
(define-map registration-claims
  uint ;; ownership-id
  {
    claimed-amount: uint,
    claimed-at: uint,
    claimed-by: principal
  }
)

;; Usage reward claims
(define-map usage-claims
  { ownership-id: uint, claim-period: uint }
  {
    claimed-amount: uint,
    carbon-earned: uint,
    claimed-at: uint,
    usage-hours: uint
  }
)

;; User reward history
(define-map user-rewards
  principal
  {
    total-registration-rewards: uint,
    total-usage-rewards: uint,
    total-carbon-credits: uint,
    last-claim: uint,
    penalty-points: uint
  }
)

;; Geographic multipliers by region
(define-map geo-multipliers
  (string-ascii 20) ;; region code
  uint ;; multiplier percentage
)

;; Approved contracts for minting
(define-map approved-contracts
  principal
  bool
)

;; Penalty tracking
(define-map penalty-records
  { user: principal, offense-type: (string-ascii 20) }
  {
    penalty-amount: uint,
    applied-at: uint,
    reason: (string-ascii 100)
  }
)

;; ===== TOKEN FUNCTIONS =====

;; Mint STOVE tokens (internal use)
(define-private (mint-stove-tokens (recipient principal) (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? stove-balances recipient)))
      (new-supply (+ (var-get total-stove-supply) amount))
    )
    (asserts! (<= new-supply MAX_SUPPLY) ERR_INVALID_AMOUNT)
    (map-set stove-balances recipient (+ current-balance amount))
    (var-set total-stove-supply new-supply)
    (ok amount)
  )
)

;; Mint Carbon Credit tokens (internal use)
(define-private (mint-carbon-tokens (recipient principal) (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? carbon-balances recipient)))
      (new-supply (+ (var-get total-carbon-supply) amount))
    )
    (asserts! (<= new-supply CARBON_MAX_SUPPLY) ERR_INVALID_AMOUNT)
    (map-set carbon-balances recipient (+ current-balance amount))
    (var-set total-carbon-supply new-supply)
    (ok amount)
  )
)

;; Transfer STOVE tokens
(define-public (transfer-stove (amount uint) (sender principal) (recipient principal))
  (let
    (
      (sender-balance (default-to u0 (map-get? stove-balances sender)))
      (recipient-balance (default-to u0 (map-get? stove-balances recipient)))
    )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (or (is-eq tx-sender sender) (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
    
    (map-set stove-balances sender (- sender-balance amount))
    (map-set stove-balances recipient (+ recipient-balance amount))
    (ok true)
  )
)

;; ===== PUBLIC FUNCTIONS =====

;; Initialize treasury (admin only)
(define-public (initialize-treasury (initial-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-eq (var-get total-stove-supply) u0) ERR_UNAUTHORIZED) ;; Can only initialize once
    (unwrap-panic (mint-stove-tokens CONTRACT_OWNER initial-amount))
    (var-set treasury-balance initial-amount)
    (ok true)
  )
)

;; Claim registration subsidy (simplified to work without cross-contract calls)
(define-public (claim-registration-subsidy (ownership-id uint) (base-subsidy uint) (efficiency-rating uint))
  (let
    (
      (existing-claim (map-get? registration-claims ownership-id))
      (multiplier (if (>= efficiency-rating u4) u15 u10)) ;; 1.5x for 4-5 star stoves
      (subsidy-amount (/ (* base-subsidy multiplier) u10))
      (user-reward-data (default-to { total-registration-rewards: u0, total-usage-rewards: u0, total-carbon-credits: u0, last-claim: u0, penalty-points: u0 } (map-get? user-rewards tx-sender)))
    )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-none existing-claim) ERR_ALREADY_CLAIMED)
    (asserts! (> base-subsidy u0) ERR_INVALID_AMOUNT)
    (asserts! (and (>= efficiency-rating u1) (<= efficiency-rating u5)) ERR_INVALID_AMOUNT)
    (asserts! (>= (var-get treasury-balance) subsidy-amount) ERR_INSUFFICIENT_BALANCE)
    
    ;; Record the claim
    (map-set registration-claims
      ownership-id
      {
        claimed-amount: subsidy-amount,
        claimed-at: stacks-block-height,
        claimed-by: tx-sender
      }
    )
    
    ;; Update user rewards tracking
    (map-set user-rewards
      tx-sender
      (merge user-reward-data
        {
          total-registration-rewards: (+ (get total-registration-rewards user-reward-data) subsidy-amount),
          last-claim: stacks-block-height
        }
      )
    )
    
    ;; Transfer tokens
    (unwrap-panic (mint-stove-tokens tx-sender subsidy-amount))
    (var-set treasury-balance (- (var-get treasury-balance) subsidy-amount))
    (var-set total-subsidies-distributed (+ (var-get total-subsidies-distributed) subsidy-amount))
    
    (ok subsidy-amount)
  )
)

;; Claim usage rewards (simplified to work without cross-contract calls)
(define-public (claim-usage-rewards (ownership-id uint) (usage-hours uint) (efficiency-rating uint) (carbon-per-year uint) (region (string-ascii 20)))
  (let
    (
      (current-period (/ stacks-block-height BLOCKS_PER_WEEK))
      (existing-claim (map-get? usage-claims { ownership-id: ownership-id, claim-period: current-period }))
      (base-reward (var-get base-usage-reward))
      (geo-multiplier (default-to (var-get default-geo-multiplier) (map-get? geo-multipliers region)))
      (efficiency-bonus efficiency-rating)
      (reward-amount (/ (* (* (* base-reward usage-hours) geo-multiplier) (+ u10 efficiency-bonus)) u1000))
      (carbon-amount (/ (* usage-hours carbon-per-year) (* u365 u24))) ;; Hourly carbon calculation
      (user-reward-data (default-to { total-registration-rewards: u0, total-usage-rewards: u0, total-carbon-credits: u0, last-claim: u0, penalty-points: u0 } (map-get? user-rewards tx-sender)))
    )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-none existing-claim) ERR_ALREADY_CLAIMED)
    (asserts! (> usage-hours u0) ERR_INVALID_AMOUNT)
    (asserts! (and (>= efficiency-rating u1) (<= efficiency-rating u5)) ERR_INVALID_AMOUNT)
    (asserts! (> carbon-per-year u0) ERR_INVALID_AMOUNT)
    (asserts! (>= stacks-block-height (+ (get last-claim user-reward-data) MIN_CLAIM_INTERVAL)) ERR_CLAIM_TOO_RECENT)
    
    ;; Record the claim
    (map-set usage-claims
      { ownership-id: ownership-id, claim-period: current-period }
      {
        claimed-amount: reward-amount,
        carbon-earned: carbon-amount,
        claimed-at: stacks-block-height,
        usage-hours: usage-hours
      }
    )
    
    ;; Update user rewards tracking
    (map-set user-rewards
      tx-sender
      (merge user-reward-data
        {
          total-usage-rewards: (+ (get total-usage-rewards user-reward-data) reward-amount),
          total-carbon-credits: (+ (get total-carbon-credits user-reward-data) carbon-amount),
          last-claim: stacks-block-height
        }
      )
    )
    
    ;; Mint tokens
    (unwrap-panic (mint-stove-tokens tx-sender reward-amount))
    (unwrap-panic (mint-carbon-tokens tx-sender carbon-amount))
    
    (var-set total-usage-rewards-distributed (+ (var-get total-usage-rewards-distributed) reward-amount))
    
    (ok { stove-reward: reward-amount, carbon-reward: carbon-amount })
  )
)

;; Set geographic multiplier (admin only)
(define-public (set-geo-multiplier (region (string-ascii 20)) (multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (>= multiplier u50) (<= multiplier u300)) ERR_INVALID_MULTIPLIER) ;; 0.5x to 3.0x
    (map-set geo-multipliers region multiplier)
    (ok true)
  )
)

;; Apply penalty (admin only)
(define-public (apply-penalty (user principal) (penalty-amount uint) (offense-type (string-ascii 20)) (reason (string-ascii 100)))
  (let
    (
      (user-balance (default-to u0 (map-get? stove-balances user)))
      (user-reward-data (default-to { total-registration-rewards: u0, total-usage-rewards: u0, total-carbon-credits: u0, last-claim: u0, penalty-points: u0 } (map-get? user-rewards user)))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= penalty-amount user-balance) ERR_INSUFFICIENT_BALANCE)
    
    ;; Record penalty
    (map-set penalty-records
      { user: user, offense-type: offense-type }
      {
        penalty-amount: penalty-amount,
        applied-at: stacks-block-height,
        reason: reason
      }
    )
    
    ;; Update user rewards (add penalty points)
    (map-set user-rewards
      user
      (merge user-reward-data
        { penalty-points: (+ (get penalty-points user-reward-data) u1) }
      )
    )
    
    ;; Deduct tokens
    (map-set stove-balances user (- user-balance penalty-amount))
    (var-set treasury-balance (+ (var-get treasury-balance) penalty-amount))
    
    (ok true)
  )
)

;; Pause/unpause contract (admin only)
(define-public (set-contract-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused paused)
    (ok true)
  )
)

;; Update base usage reward (admin only)
(define-public (set-base-usage-reward (new-reward uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set base-usage-reward new-reward)
    (ok true)
  )
)

;; ===== READ-ONLY FUNCTIONS =====

;; Get STOVE token balance
(define-read-only (get-stove-balance (user principal))
  (default-to u0 (map-get? stove-balances user))
)

;; Get Carbon Credit balance
(define-read-only (get-carbon-balance (user principal))
  (default-to u0 (map-get? carbon-balances user))
)

;; Get registration claim info
(define-read-only (get-registration-claim (ownership-id uint))
  (map-get? registration-claims ownership-id)
)

;; Get usage claim info
(define-read-only (get-usage-claim (ownership-id uint) (claim-period uint))
  (map-get? usage-claims { ownership-id: ownership-id, claim-period: claim-period })
)

;; Get user reward summary
(define-read-only (get-user-rewards (user principal))
  (default-to
    {
      total-registration-rewards: u0,
      total-usage-rewards: u0,
      total-carbon-credits: u0,
      last-claim: u0,
      penalty-points: u0
    }
    (map-get? user-rewards user)
  )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-stove-supply: (var-get total-stove-supply),
    total-carbon-supply: (var-get total-carbon-supply),
    total-subsidies-distributed: (var-get total-subsidies-distributed),
    total-usage-rewards-distributed: (var-get total-usage-rewards-distributed),
    treasury-balance: (var-get treasury-balance),
    contract-paused: (var-get contract-paused),
    base-usage-reward: (var-get base-usage-reward)
  }
)

;; Get geographic multiplier
(define-read-only (get-geo-multiplier (region (string-ascii 20)))
  (default-to (var-get default-geo-multiplier) (map-get? geo-multipliers region))
)

;; Calculate potential usage reward (simplified to work without cross-contract calls)
(define-read-only (calculate-usage-reward (usage-hours uint) (efficiency-rating uint) (carbon-per-year uint) (region (string-ascii 20)))
  (let
    (
      (base-reward (var-get base-usage-reward))
      (geo-multiplier (default-to (var-get default-geo-multiplier) (map-get? geo-multipliers region)))
      (efficiency-bonus efficiency-rating)
      (reward-amount (/ (* (* (* base-reward usage-hours) geo-multiplier) (+ u10 efficiency-bonus)) u1000))
      (carbon-amount (/ (* usage-hours carbon-per-year) (* u365 u24)))
    )
    { stove-reward: reward-amount, carbon-reward: carbon-amount }
  )
)

;; Get penalty record
(define-read-only (get-penalty-record (user principal) (offense-type (string-ascii 20)))
  (map-get? penalty-records { user: user, offense-type: offense-type })
)

;; Check if user can claim rewards
(define-read-only (can-claim-rewards (user principal))
  (let
    (
      (user-data (default-to { total-registration-rewards: u0, total-usage-rewards: u0, total-carbon-credits: u0, last-claim: u0, penalty-points: u0 } (map-get? user-rewards user)))
    )
    {
      can-claim: (>= stacks-block-height (+ (get last-claim user-data) MIN_CLAIM_INTERVAL)),
      next-claim-block: (+ (get last-claim user-data) MIN_CLAIM_INTERVAL),
      penalty-points: (get penalty-points user-data)
    }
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

