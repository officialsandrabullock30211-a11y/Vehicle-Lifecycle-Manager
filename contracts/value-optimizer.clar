;; title: value-optimizer
;; version: 1.0.0
;; summary: Market timing, upgrade recommendations, insurance optimization, resale maximization
;; description: Smart contract for comprehensive vehicle value optimization and financial planning

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INVALID_AMOUNT (err u400))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_INPUT (err u403))

;; Market timing recommendations
(define-constant TIMING_HOLD u1)
(define-constant TIMING_SELL_SOON u2)
(define-constant TIMING_SELL_NOW u3)
(define-constant TIMING_UPGRADE u4)

;; Insurance optimization levels
(define-constant INSURANCE_OPTIMAL u1)
(define-constant INSURANCE_REVIEW u2)
(define-constant INSURANCE_SWITCH u3)
(define-constant INSURANCE_CRITICAL u4)

;; Upgrade categories
(define-constant UPGRADE_PERFORMANCE u1)
(define-constant UPGRADE_SAFETY u2)
(define-constant UPGRADE_TECHNOLOGY u3)
(define-constant UPGRADE_EFFICIENCY u4)
(define-constant UPGRADE_AESTHETIC u5)

;; Financial constants
(define-constant MICRO_STX_UNIT u1000000) ;; 1 STX = 1,000,000 micro-STX
(define-constant MAX_VEHICLE_VALUE u100000000) ;; $1000.00 in micro-STX
(define-constant DEPRECIATION_RATE u15) ;; 15% annual depreciation

;; data vars
(define-data-var total-vehicles uint u0)
(define-data-var total-valuations uint u0)
(define-data-var contract-active bool true)
(define-data-var market-trend-factor uint u100) ;; 100 = neutral market

;; data maps
(define-map vehicle-values
    { vehicle-id: uint }
    {
        owner: principal,
        current-value: uint,
        purchase-price: uint,
        market-value: uint,
        depreciation-rate: uint,
        last-valuation: uint,
        resale-score: uint,
        created-at: uint
    }
)

(define-map insurance-profiles
    { vehicle-id: uint }
    {
        provider: (string-ascii 50),
        annual-premium: uint,
        deductible: uint,
        coverage-level: uint,
        last-review: uint,
        optimization-score: uint,
        potential-savings: uint
    }
)

(define-map upgrade-recommendations
    { vehicle-id: uint, upgrade-id: uint }
    {
        category: uint,
        description: (string-ascii 200),
        estimated-cost: uint,
        value-impact: uint,
        roi-score: uint,
        priority: uint,
        recommended-date: uint
    }
)

(define-map market-analysis
    { vehicle-id: uint }
    {
        current-demand: uint,
        seasonal-factor: uint,
        regional-factor: uint,
        timing-recommendation: uint,
        optimal-sell-date: uint,
        price-trend: uint,
        market-position: uint
    }
)

(define-map financial-tracking
    { vehicle-id: uint }
    {
        total-investment: uint,
        maintenance-costs: uint,
        insurance-costs: uint,
        fuel-costs: uint,
        upgrade-costs: uint,
        total-costs: uint,
        cost-per-mile: uint
    }
)

(define-map resale-preparation
    { vehicle-id: uint }
    {
        condition-score: uint,
        market-readiness: uint,
        documentation-complete: bool,
        recommended-repairs: (list 5 (string-ascii 100)),
        estimated-prep-cost: uint,
        potential-return: uint
    }
)

(define-map vehicle-counters
    { vehicle-id: uint }
    {
        valuation-count: uint,
        upgrade-count: uint,
        analysis-count: uint
    }
)

;; public functions

;; Initialize vehicle value tracking
(define-public (initialize-vehicle-value (vehicle-id uint) (purchase-price uint) (current-mileage uint))
    (let (
        (owner tx-sender)
        (estimated-value (calculate-initial-value purchase-price current-mileage))
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (> purchase-price u0) ERR_INVALID_INPUT)
        (asserts! (<= purchase-price MAX_VEHICLE_VALUE) ERR_INVALID_INPUT)
        
        (map-set vehicle-values
            { vehicle-id: vehicle-id }
            {
                owner: owner,
                current-value: estimated-value,
                purchase-price: purchase-price,
                market-value: estimated-value,
                depreciation-rate: DEPRECIATION_RATE,
                last-valuation: stacks-block-height,
                resale-score: u75, ;; Starting resale score
                created-at: stacks-block-height
            }
        )
        
        (map-set financial-tracking
            { vehicle-id: vehicle-id }
            {
                total-investment: purchase-price,
                maintenance-costs: u0,
                insurance-costs: u0,
                fuel-costs: u0,
                upgrade-costs: u0,
                total-costs: purchase-price,
                cost-per-mile: u0
            }
        )
        
        (map-set vehicle-counters
            { vehicle-id: vehicle-id }
            { valuation-count: u1, upgrade-count: u0, analysis-count: u0 }
        )
        
        (var-set total-vehicles (+ (var-get total-vehicles) u1))
        (ok vehicle-id)
    )
)

;; Update insurance information
(define-public (update-insurance (vehicle-id uint) (provider (string-ascii 50)) 
                                (annual-premium uint) (deductible uint) (coverage-level uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-values { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (optimization-score (calculate-insurance-score annual-premium coverage-level))
        (potential-savings (calculate-potential-savings annual-premium coverage-level))
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get owner vehicle) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (> annual-premium u0) ERR_INVALID_INPUT)
        (asserts! (and (>= coverage-level u1) (<= coverage-level u5)) ERR_INVALID_INPUT)
        
        (map-set insurance-profiles
            { vehicle-id: vehicle-id }
            {
                provider: provider,
                annual-premium: annual-premium,
                deductible: deductible,
                coverage-level: coverage-level,
                last-review: stacks-block-height,
                optimization-score: optimization-score,
                potential-savings: potential-savings
            }
        )
        
        (ok optimization-score)
    )
)

;; Add upgrade recommendation
(define-public (add-upgrade-recommendation (vehicle-id uint) (category uint) 
                                          (description (string-ascii 200)) (estimated-cost uint) (value-impact uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-values { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (counters (unwrap! (map-get? vehicle-counters { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (upgrade-id (+ (get upgrade-count counters) u1))
        (roi-score (calculate-roi-score estimated-cost value-impact))
        (priority (calculate-upgrade-priority category roi-score))
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get owner vehicle) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-valid-upgrade-category category) ERR_INVALID_INPUT)
        (asserts! (> estimated-cost u0) ERR_INVALID_INPUT)
        
        (map-set upgrade-recommendations
            { vehicle-id: vehicle-id, upgrade-id: upgrade-id }
            {
                category: category,
                description: description,
                estimated-cost: estimated-cost,
                value-impact: value-impact,
                roi-score: roi-score,
                priority: priority,
                recommended-date: (+ stacks-block-height u4320) ;; ~1 month
            }
        )
        
        (map-set vehicle-counters
            { vehicle-id: vehicle-id }
            (merge counters { upgrade-count: upgrade-id })
        )
        
        (ok upgrade-id)
    )
)

;; Perform market analysis
(define-public (perform-market-analysis (vehicle-id uint) (current-mileage uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-values { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (counters (unwrap! (map-get? vehicle-counters { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (analysis-id (+ (get analysis-count counters) u1))
        (demand-score (calculate-demand-score vehicle-id))
        (timing-rec (calculate-timing-recommendation demand-score))
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get owner vehicle) tx-sender) ERR_UNAUTHORIZED)
        
        (let (
            (new-market-value (calculate-market-value (get purchase-price vehicle) current-mileage))
        )
            (map-set market-analysis
                { vehicle-id: vehicle-id }
                {
                    current-demand: demand-score,
                    seasonal-factor: u100, ;; Neutral for demo
                    regional-factor: u105,  ;; 5% premium for demo
                    timing-recommendation: timing-rec,
                    optimal-sell-date: (+ stacks-block-height u8640), ;; ~2 months
                    price-trend: (var-get market-trend-factor),
                    market-position: (if (> (get current-value vehicle) u0)
                        (/ (* new-market-value u100) (get current-value vehicle))
                        u100)
                }
            )
            
            ;; Update vehicle market value
            (map-set vehicle-values
                { vehicle-id: vehicle-id }
                (merge vehicle {
                    market-value: new-market-value,
                    last-valuation: stacks-block-height
                })
            )
            
            (map-set vehicle-counters
                { vehicle-id: vehicle-id }
                (merge counters { analysis-count: analysis-id })
            )
            
            (var-set total-valuations (+ (var-get total-valuations) u1))
            (ok timing-rec)
        )
    )
)

;; Update financial tracking
(define-public (update-costs (vehicle-id uint) (maintenance-cost uint) 
                            (insurance-cost uint) (fuel-cost uint) (current-mileage uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-values { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (current-tracking (default-to 
            { total-investment: u0, maintenance-costs: u0, insurance-costs: u0, 
              fuel-costs: u0, upgrade-costs: u0, total-costs: u0, cost-per-mile: u0 }
            (map-get? financial-tracking { vehicle-id: vehicle-id })
        ))
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get owner vehicle) tx-sender) ERR_UNAUTHORIZED)
        
        (let (
            (new-maintenance (+ (get maintenance-costs current-tracking) maintenance-cost))
            (new-insurance (+ (get insurance-costs current-tracking) insurance-cost))
            (new-fuel (+ (get fuel-costs current-tracking) fuel-cost))
            (new-total (+ (get total-investment current-tracking) maintenance-cost insurance-cost fuel-cost))
            (cost-per-mile (if (> current-mileage u0) (/ new-total current-mileage) u0))
        )
            (map-set financial-tracking
                { vehicle-id: vehicle-id }
                (merge current-tracking {
                    maintenance-costs: new-maintenance,
                    insurance-costs: new-insurance,
                    fuel-costs: new-fuel,
                    total-costs: new-total,
                    cost-per-mile: cost-per-mile
                })
            )
            
            (ok cost-per-mile)
        )
    )
)

;; Prepare for resale
(define-public (prepare-resale (vehicle-id uint) (condition-score uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-values { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (market-readiness (calculate-market-readiness condition-score))
        (prep-cost (calculate-preparation-cost condition-score))
        (potential-return (calculate-resale-return vehicle-id condition-score))
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get owner vehicle) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (and (>= condition-score u1) (<= condition-score u100)) ERR_INVALID_INPUT)
        
        (map-set resale-preparation
            { vehicle-id: vehicle-id }
            {
                condition-score: condition-score,
                market-readiness: market-readiness,
                documentation-complete: false,
                recommended-repairs: (list),
                estimated-prep-cost: prep-cost,
                potential-return: potential-return
            }
        )
        
        ;; Update vehicle resale score
        (map-set vehicle-values
            { vehicle-id: vehicle-id }
            (merge vehicle {
                resale-score: (calculate-resale-score condition-score market-readiness)
            })
        )
        
        (ok potential-return)
    )
)

;; read only functions

;; Get vehicle value information
(define-read-only (get-vehicle-value (vehicle-id uint))
    (map-get? vehicle-values { vehicle-id: vehicle-id })
)

;; Get insurance profile
(define-read-only (get-insurance-profile (vehicle-id uint))
    (map-get? insurance-profiles { vehicle-id: vehicle-id })
)

;; Get upgrade recommendation
(define-read-only (get-upgrade-recommendation (vehicle-id uint) (upgrade-id uint))
    (map-get? upgrade-recommendations { vehicle-id: vehicle-id, upgrade-id: upgrade-id })
)

;; Get market analysis
(define-read-only (get-market-analysis (vehicle-id uint))
    (map-get? market-analysis { vehicle-id: vehicle-id })
)

;; Get financial tracking
(define-read-only (get-financial-tracking (vehicle-id uint))
    (map-get? financial-tracking { vehicle-id: vehicle-id })
)

;; Get resale preparation
(define-read-only (get-resale-preparation (vehicle-id uint))
    (map-get? resale-preparation { vehicle-id: vehicle-id })
)

;; Calculate total cost of ownership
(define-read-only (calculate-total-ownership-cost (vehicle-id uint))
    (let (
        (tracking (unwrap! (map-get? financial-tracking { vehicle-id: vehicle-id }) (err u404)))
        (vehicle (unwrap! (map-get? vehicle-values { vehicle-id: vehicle-id }) (err u404)))
        (depreciation (- (get purchase-price vehicle) (get current-value vehicle)))
    )
        (ok (+ (get total-costs tracking) depreciation))
    )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-vehicles: (var-get total-vehicles),
        total-valuations: (var-get total-valuations),
        market-trend-factor: (var-get market-trend-factor),
        contract-active: (var-get contract-active)
    }
)

;; private functions

;; Validate upgrade category
(define-private (is-valid-upgrade-category (category uint))
    (and (>= category UPGRADE_PERFORMANCE) (<= category UPGRADE_AESTHETIC))
)

;; Calculate initial vehicle value
(define-private (calculate-initial-value (purchase-price uint) (mileage uint))
    (let (
        (mileage-penalty (/ (* mileage u10) u1000)) ;; 1% penalty per 10k miles
        (adjusted-value (if (> mileage-penalty purchase-price) u0 (- purchase-price mileage-penalty)))
    )
        adjusted-value
    )
)

;; Calculate insurance optimization score
(define-private (calculate-insurance-score (premium uint) (coverage uint))
    (let (
        (base-score u50)
        (coverage-bonus (* coverage u10))
        (premium-penalty (/ premium u10000)) ;; Penalty for high premiums
    )
        (if (> premium-penalty (+ base-score coverage-bonus)) 
            u10
            (- (+ base-score coverage-bonus) premium-penalty))
    )
)

;; Calculate potential insurance savings
(define-private (calculate-potential-savings (premium uint) (coverage uint))
    (let (
        (market-average (* coverage u20000)) ;; $200 per coverage level
    )
        (if (> premium market-average) (- premium market-average) u0)
    )
)

;; Calculate ROI score for upgrades
(define-private (calculate-roi-score (cost uint) (value-impact uint))
    (if (> cost u0)
        (/ (* value-impact u100) cost)
        u0
    )
)

;; Calculate upgrade priority
(define-private (calculate-upgrade-priority (category uint) (roi-score uint))
    (let (
        (category-weight (if (is-eq category UPGRADE_SAFETY) u5
                           (if (is-eq category UPGRADE_EFFICIENCY) u4
                               (if (is-eq category UPGRADE_TECHNOLOGY) u3
                                   (if (is-eq category UPGRADE_PERFORMANCE) u2 u1)))))
        (roi-factor (/ roi-score u20))
    )
        (+ category-weight roi-factor)
    )
)

;; Calculate demand score
(define-private (calculate-demand-score (vehicle-id uint))
    ;; Simplified demand calculation
    (let (
        (base-demand u75)
        (market-factor (var-get market-trend-factor))
    )
        (/ (* base-demand market-factor) u100)
    )
)

;; Calculate current market value
(define-private (calculate-market-value (purchase-price uint) (mileage uint))
    (let (
        (depreciation-factor (+ DEPRECIATION_RATE (/ mileage u10000)))
        (market-adjustment (var-get market-trend-factor))
        (base-value (- purchase-price (/ (* purchase-price depreciation-factor) u100)))
    )
        (/ (* base-value market-adjustment) u100)
    )
)

;; Calculate timing recommendation
(define-private (calculate-timing-recommendation (demand-score uint))
    (if (>= demand-score u90) TIMING_SELL_NOW
        (if (>= demand-score u70) TIMING_SELL_SOON
            (if (>= demand-score u50) TIMING_HOLD TIMING_UPGRADE)))
)

;; Calculate market readiness
(define-private (calculate-market-readiness (condition-score uint))
    (/ (* condition-score u85) u100) ;; 85% of condition score
)

;; Calculate preparation cost
(define-private (calculate-preparation-cost (condition-score uint))
    (let (
        (base-cost u50000) ;; $500 base preparation
        (condition-factor (- u100 condition-score))
    )
        (+ base-cost (/ (* base-cost condition-factor) u100))
    )
)

;; Calculate resale return
(define-private (calculate-resale-return (vehicle-id uint) (condition-score uint))
    (let (
        (vehicle (unwrap-panic (map-get? vehicle-values { vehicle-id: vehicle-id })))
        (market-value (get market-value vehicle))
        (condition-bonus (/ (* market-value condition-score) u200))
    )
        (+ market-value condition-bonus)
    )
)

;; Calculate resale score
(define-private (calculate-resale-score (condition-score uint) (market-readiness uint))
    (/ (+ condition-score market-readiness) u2)
)
