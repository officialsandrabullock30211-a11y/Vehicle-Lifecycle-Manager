;; title: health-monitor
;; version: 1.0.0
;; summary: Diagnostic interpretation, wear prediction, recall tracking, maintenance scheduling
;; description: Smart contract for comprehensive vehicle health monitoring and predictive maintenance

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

;; Diagnostic severity levels
(define-constant SEVERITY_INFO u1)
(define-constant SEVERITY_WARNING u2)
(define-constant SEVERITY_CRITICAL u3)
(define-constant SEVERITY_EMERGENCY u4)

;; Maintenance types
(define-constant MAINTENANCE_ROUTINE u1)
(define-constant MAINTENANCE_PREVENTIVE u2)
(define-constant MAINTENANCE_CORRECTIVE u3)
(define-constant MAINTENANCE_EMERGENCY u4)

;; System components
(define-constant COMPONENT_ENGINE u1)
(define-constant COMPONENT_TRANSMISSION u2)
(define-constant COMPONENT_BRAKES u3)
(define-constant COMPONENT_SUSPENSION u4)
(define-constant COMPONENT_ELECTRICAL u5)

;; Wear prediction constants
(define-constant WEAR_EXCELLENT u1)  ;; 0-20%
(define-constant WEAR_GOOD u2)       ;; 21-40%
(define-constant WEAR_FAIR u3)       ;; 41-60%
(define-constant WEAR_POOR u4)       ;; 61-80%
(define-constant WEAR_CRITICAL u5)   ;; 81-100%

;; data vars
(define-data-var total-vehicles uint u0)
(define-data-var total-diagnostics uint u0)
(define-data-var total-recalls uint u0)
(define-data-var contract-active bool true)

;; data maps
(define-map vehicle-profiles
    { vehicle-id: uint }
    {
        owner: principal,
        vin: (string-ascii 17),
        make: (string-ascii 20),
        model: (string-ascii 30),
        year: uint,
        mileage: uint,
        last-service: uint,
        health-score: uint,
        created-at: uint
    }
)

(define-map diagnostic-records
    { vehicle-id: uint, diagnostic-id: uint }
    {
        code: (string-ascii 10),
        description: (string-ascii 200),
        severity: uint,
        component: uint,
        detected-at: uint,
        resolved: bool,
        resolution-cost: uint
    }
)

(define-map component-wear
    { vehicle-id: uint, component-id: uint }
    {
        current-condition: uint,
        wear-percentage: uint,
        last-inspection: uint,
        predicted-replacement: uint,
        replacement-cost: uint,
        priority: uint
    }
)

(define-map maintenance-schedule
    { vehicle-id: uint, service-id: uint }
    {
        service-type: uint,
        description: (string-ascii 100),
        due-mileage: uint,
        due-date: uint,
        estimated-cost: uint,
        completed: bool,
        completion-date: uint
    }
)

(define-map recall-tracking
    { vehicle-id: uint, recall-id: uint }
    {
        recall-number: (string-ascii 20),
        description: (string-ascii 300),
        severity: uint,
        affected-component: uint,
        remedy-available: bool,
        repair-completed: bool,
        repair-date: uint
    }
)

(define-map vehicle-counters
    { vehicle-id: uint }
    {
        diagnostic-count: uint,
        service-count: uint,
        recall-count: uint
    }
)

;; public functions

;; Initialize vehicle health profile
(define-public (initialize-vehicle (vin (string-ascii 17)) (make (string-ascii 20)) 
                                  (model (string-ascii 30)) (year uint) (mileage uint))
    (let (
        (vehicle-id (+ (var-get total-vehicles) u1))
        (owner tx-sender)
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (and (> year u1900) (< year u2030)) ERR_INVALID_INPUT)
        (asserts! (<= mileage u500000) ERR_INVALID_INPUT) ;; Max 500k miles
        
        (map-set vehicle-profiles
            { vehicle-id: vehicle-id }
            {
                owner: owner,
                vin: vin,
                make: make,
                model: model,
                year: year,
                mileage: mileage,
                last-service: u0,
                health-score: u95, ;; New vehicle starts with high health score
                created-at: stacks-block-height
            }
        )
        
        (map-set vehicle-counters
            { vehicle-id: vehicle-id }
            { diagnostic-count: u0, service-count: u0, recall-count: u0 }
        )
        
        (var-set total-vehicles vehicle-id)
        (ok vehicle-id)
    )
)

;; Log diagnostic trouble code
(define-public (log-diagnostic (vehicle-id uint) (code (string-ascii 10)) 
                              (description (string-ascii 200)) (severity uint) (component uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-profiles { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (counters (unwrap! (map-get? vehicle-counters { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (diagnostic-id (+ (get diagnostic-count counters) u1))
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get owner vehicle) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-valid-severity severity) ERR_INVALID_INPUT)
        (asserts! (is-valid-component component) ERR_INVALID_INPUT)
        
        (map-set diagnostic-records
            { vehicle-id: vehicle-id, diagnostic-id: diagnostic-id }
            {
                code: code,
                description: description,
                severity: severity,
                component: component,
                detected-at: stacks-block-height,
                resolved: false,
                resolution-cost: u0
            }
        )
        
        ;; Update counters and health score
        (map-set vehicle-counters
            { vehicle-id: vehicle-id }
            (merge counters { diagnostic-count: diagnostic-id })
        )
        
        (try! (update-health-score vehicle-id severity))
        (var-set total-diagnostics (+ (var-get total-diagnostics) u1))
        
        (ok diagnostic-id)
    )
)

;; Schedule maintenance service
(define-public (schedule-maintenance (vehicle-id uint) (description (string-ascii 100)) 
                                    (service-type uint) (due-mileage uint) (estimated-cost uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-profiles { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (counters (unwrap! (map-get? vehicle-counters { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (service-id (+ (get service-count counters) u1))
        (due-date (+ stacks-block-height u1440)) ;; ~10 days from now
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get owner vehicle) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-valid-maintenance-type service-type) ERR_INVALID_INPUT)
        (asserts! (> due-mileage (get mileage vehicle)) ERR_INVALID_INPUT)
        
        (map-set maintenance-schedule
            { vehicle-id: vehicle-id, service-id: service-id }
            {
                service-type: service-type,
                description: description,
                due-mileage: due-mileage,
                due-date: due-date,
                estimated-cost: estimated-cost,
                completed: false,
                completion-date: u0
            }
        )
        
        (map-set vehicle-counters
            { vehicle-id: vehicle-id }
            (merge counters { service-count: service-id })
        )
        
        (ok service-id)
    )
)

;; Update component wear assessment
(define-public (update-component-wear (vehicle-id uint) (component-id uint) 
                                     (wear-percentage uint) (replacement-cost uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-profiles { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (wear-condition (calculate-wear-condition wear-percentage))
        (predicted-replacement (+ stacks-block-height (calculate-replacement-timeline wear-percentage)))
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get owner vehicle) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-valid-component component-id) ERR_INVALID_INPUT)
        (asserts! (<= wear-percentage u100) ERR_INVALID_INPUT)
        
        (map-set component-wear
            { vehicle-id: vehicle-id, component-id: component-id }
            {
                current-condition: wear-condition,
                wear-percentage: wear-percentage,
                last-inspection: stacks-block-height,
                predicted-replacement: predicted-replacement,
                replacement-cost: replacement-cost,
                priority: (calculate-priority wear-percentage)
            }
        )
        
        (ok wear-condition)
    )
)

;; Add recall notification
(define-public (add-recall (vehicle-id uint) (recall-number (string-ascii 20)) 
                          (description (string-ascii 300)) (severity uint) (affected-component uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-profiles { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (counters (unwrap! (map-get? vehicle-counters { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (recall-id (+ (get recall-count counters) u1))
    )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED) ;; Only contract owner can add recalls
        (asserts! (is-valid-severity severity) ERR_INVALID_INPUT)
        (asserts! (is-valid-component affected-component) ERR_INVALID_INPUT)
        
        (map-set recall-tracking
            { vehicle-id: vehicle-id, recall-id: recall-id }
            {
                recall-number: recall-number,
                description: description,
                severity: severity,
                affected-component: affected-component,
                remedy-available: true,
                repair-completed: false,
                repair-date: u0
            }
        )
        
        (map-set vehicle-counters
            { vehicle-id: vehicle-id }
            (merge counters { recall-count: recall-id })
        )
        
        (var-set total-recalls (+ (var-get total-recalls) u1))
        (ok recall-id)
    )
)

;; Complete maintenance service
(define-public (complete-maintenance (vehicle-id uint) (service-id uint) (actual-cost uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-profiles { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (service (unwrap! (map-get? maintenance-schedule { vehicle-id: vehicle-id, service-id: service-id }) ERR_NOT_FOUND))
    )
        (asserts! (is-eq (var-get contract-active) true) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get owner vehicle) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get completed service) false) ERR_INVALID_INPUT)
        
        (map-set maintenance-schedule
            { vehicle-id: vehicle-id, service-id: service-id }
            (merge service {
                completed: true,
                completion-date: stacks-block-height
            })
        )
        
        ;; Update vehicle last service date and potentially improve health score
        (map-set vehicle-profiles
            { vehicle-id: vehicle-id }
            (merge vehicle {
                last-service: stacks-block-height
            })
        )
        
        (try! (improve-health-score vehicle-id (get service-type service)))
        (ok true)
    )
)

;; read only functions

;; Get vehicle profile
(define-read-only (get-vehicle-profile (vehicle-id uint))
    (map-get? vehicle-profiles { vehicle-id: vehicle-id })
)

;; Get diagnostic record
(define-read-only (get-diagnostic (vehicle-id uint) (diagnostic-id uint))
    (map-get? diagnostic-records { vehicle-id: vehicle-id, diagnostic-id: diagnostic-id })
)

;; Get component wear status
(define-read-only (get-component-wear (vehicle-id uint) (component-id uint))
    (map-get? component-wear { vehicle-id: vehicle-id, component-id: component-id })
)

;; Get maintenance schedule
(define-read-only (get-maintenance (vehicle-id uint) (service-id uint))
    (map-get? maintenance-schedule { vehicle-id: vehicle-id, service-id: service-id })
)

;; Get recall information
(define-read-only (get-recall (vehicle-id uint) (recall-id uint))
    (map-get? recall-tracking { vehicle-id: vehicle-id, recall-id: recall-id })
)

;; Get vehicle counters
(define-read-only (get-vehicle-counters (vehicle-id uint))
    (map-get? vehicle-counters { vehicle-id: vehicle-id })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-vehicles: (var-get total-vehicles),
        total-diagnostics: (var-get total-diagnostics),
        total-recalls: (var-get total-recalls),
        contract-active: (var-get contract-active)
    }
)

;; Calculate overall vehicle health score
(define-read-only (calculate-vehicle-health (vehicle-id uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-profiles { vehicle-id: vehicle-id }) (err u404)))
        (counters (unwrap! (map-get? vehicle-counters { vehicle-id: vehicle-id }) (err u404)))
        (base-score (get health-score vehicle))
        (diagnostic-penalty (* (get diagnostic-count counters) u2))
        (age-penalty (calculate-age-penalty (get year vehicle)))
    )
        (ok (if (> (+ diagnostic-penalty age-penalty) base-score) 
               u0 
               (- base-score (+ diagnostic-penalty age-penalty))))
    )
)

;; private functions

;; Validate severity level
(define-private (is-valid-severity (severity uint))
    (and (>= severity SEVERITY_INFO) (<= severity SEVERITY_EMERGENCY))
)

;; Validate component type
(define-private (is-valid-component (component uint))
    (and (>= component COMPONENT_ENGINE) (<= component COMPONENT_ELECTRICAL))
)

;; Validate maintenance type
(define-private (is-valid-maintenance-type (maintenance-type uint))
    (and (>= maintenance-type MAINTENANCE_ROUTINE) (<= maintenance-type MAINTENANCE_EMERGENCY))
)

;; Update vehicle health score based on diagnostic severity
(define-private (update-health-score (vehicle-id uint) (severity uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-profiles { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (current-score (get health-score vehicle))
        (penalty (if (is-eq severity SEVERITY_EMERGENCY) u15
                    (if (is-eq severity SEVERITY_CRITICAL) u10
                        (if (is-eq severity SEVERITY_WARNING) u5 u2))))
        (new-score (if (> penalty current-score) u0 (- current-score penalty)))
    )
        (map-set vehicle-profiles
            { vehicle-id: vehicle-id }
            (merge vehicle { health-score: new-score })
        )
        (ok new-score)
    )
)

;; Improve health score after maintenance
(define-private (improve-health-score (vehicle-id uint) (service-type uint))
    (let (
        (vehicle (unwrap! (map-get? vehicle-profiles { vehicle-id: vehicle-id }) ERR_NOT_FOUND))
        (current-score (get health-score vehicle))
        (improvement (if (is-eq service-type MAINTENANCE_EMERGENCY) u20
                        (if (is-eq service-type MAINTENANCE_CORRECTIVE) u15
                            (if (is-eq service-type MAINTENANCE_PREVENTIVE) u10 u5))))
        (new-score (if (> (+ current-score improvement) u100) u100 (+ current-score improvement)))
    )
        (map-set vehicle-profiles
            { vehicle-id: vehicle-id }
            (merge vehicle { health-score: new-score })
        )
        (ok new-score)
    )
)

;; Calculate wear condition based on percentage
(define-private (calculate-wear-condition (wear-percentage uint))
    (if (<= wear-percentage u20) WEAR_EXCELLENT
        (if (<= wear-percentage u40) WEAR_GOOD
            (if (<= wear-percentage u60) WEAR_FAIR
                (if (<= wear-percentage u80) WEAR_POOR WEAR_CRITICAL))))
)

;; Calculate priority based on wear percentage
(define-private (calculate-priority (wear-percentage uint))
    (if (>= wear-percentage u80) u5  ;; Critical priority
        (if (>= wear-percentage u60) u4
            (if (>= wear-percentage u40) u3
                (if (>= wear-percentage u20) u2 u1))))
)

;; Calculate replacement timeline in blocks
(define-private (calculate-replacement-timeline (wear-percentage uint))
    (if (>= wear-percentage u90) u144      ;; ~1 day
        (if (>= wear-percentage u80) u1008  ;; ~1 week
            (if (>= wear-percentage u60) u4320  ;; ~1 month
                u25920)))) ;; ~6 months

;; Calculate age penalty for health score
(define-private (calculate-age-penalty (year uint))
    (let (
        (current-year u2024) ;; Approximate current year
        (age (if (> current-year year) (- current-year year) u0))
    )
        (if (> age u10) u20
            (if (> age u5) u10
                (if (> age u2) u5 u0)))
    )
)
