;; ConsentX - Patient Consent NFT Contract
;; A smart contract for managing medical consent through NFTs
;; Implements SIP-009 NFT trait for consent tokens

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-TOKEN-OWNER (err u101))
(define-constant ERR-TOKEN-NOT-FOUND (err u102))
(define-constant ERR-CONSENT-EXPIRED (err u103))
(define-constant ERR-CONSENT-INACTIVE (err u104))
(define-constant ERR-ALREADY-CONSENTED (err u105))
(define-constant ERR-INVALID-RECIPIENT (err u106))
(define-constant ERR-MINT-FAILED (err u107))
(define-constant ERR-TRANSFER-FAILED (err u108))
(define-constant ERR-UNAUTHORIZED (err u109))

;; NFT Definition
(define-non-fungible-token consent-nft uint)

;; Data Variables
(define-data-var last-token-id uint u0)
(define-data-var contract-owner principal CONTRACT-OWNER)
(define-data-var contract-uri (optional (string-utf8 256)) none)

;; Data Maps
;; Consent metadata for each NFT
(define-map consent-metadata uint {
    patient: principal,
    provider: principal,
    procedure-type: (string-ascii 100),
    granted-at: uint,
    expires-at: uint,
    is-active: bool,
    consent-hash: (buff 32),
    created-at: uint
})

;; Token URI mapping
(define-map token-uris uint (string-utf8 256))

;; Consent history for audit trail
(define-map consent-history uint (list 50 {
    action: (string-ascii 20),
    timestamp: uint,
    actor: principal,
    metadata: (optional (string-ascii 500))
}))

;; Provider authorization mapping
(define-map authorized-providers principal bool)

;; Patient consent preferences
(define-map patient-preferences principal {
    auto-expire-days: uint,
    require-explicit-consent: bool,
    allow-emergency-override: bool
})

;; Emergency override tracking
(define-map emergency-overrides uint {
    override-by: principal,
    override-reason: (string-ascii 200),
    timestamp: uint,
    original-consent-status: bool
})

;; SIP-009 Implementation
;; Get last token ID
(define-read-only (get-last-token-id)
    (ok (var-get last-token-id))
)

;; Get token URI
(define-read-only (get-token-uri (token-id uint))
    (ok (map-get? token-uris token-id))
)

;; Get token owner
(define-read-only (get-owner (token-id uint))
    (ok (nft-get-owner? consent-nft token-id))
)

;; Transfer function
(define-public (transfer (token-id uint) (sender principal) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender sender) ERR-NOT-TOKEN-OWNER)
        (asserts! (is-some (nft-get-owner? consent-nft token-id)) ERR-TOKEN-NOT-FOUND)
        (nft-transfer? consent-nft token-id sender recipient)
    )
)

;; Administrative Functions
;; Set contract owner
(define-public (set-contract-owner (new-owner principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Set contract URI
(define-public (set-contract-uri (new-uri (string-utf8 256)))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
        (var-set contract-uri (some new-uri))
        (ok true)
    )
)

;; Authorize healthcare provider
(define-public (authorize-provider (provider principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
        (map-set authorized-providers provider true)
        (ok true)
    )
)

;; Revoke provider authorization
(define-public (revoke-provider (provider principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
        (map-delete authorized-providers provider)
        (ok true)
    )
)

;; Core Functions
;; Mint new consent NFT
(define-public (mint-consent 
    (recipient principal) 
    (procedure-type (string-ascii 100)) 
    (expires-in-blocks uint) 
    (consent-hash (buff 32))
    (token-uri (string-utf8 256)))
    (let (
        (token-id (+ (var-get last-token-id) u1))
        (current-block stacks-block-height)
        (expiry-block (+ current-block expires-in-blocks))
    )
        (asserts! (or 
            (is-eq tx-sender (var-get contract-owner))
            (default-to false (map-get? authorized-providers tx-sender))
        ) ERR-UNAUTHORIZED)
        (asserts! (not (is-eq recipient tx-sender)) ERR-INVALID-RECIPIENT)
        
        (try! (nft-mint? consent-nft token-id recipient))
        
        (map-set consent-metadata token-id {
            patient: recipient,
            provider: tx-sender,
            procedure-type: procedure-type,
            granted-at: u0,
            expires-at: expiry-block,
            is-active: false,
            consent-hash: consent-hash,
            created-at: current-block
        })
        
        (map-set token-uris token-id token-uri)
        
        (map-set consent-history token-id (list {
            action: "MINTED",
            timestamp: current-block,
            actor: tx-sender,
            metadata: (some procedure-type)
        }))
        
        (var-set last-token-id token-id)
        (ok token-id)
    )
)

;; Patient grants consent
(define-public (grant-consent (token-id uint))
    (let (
        (token-owner (unwrap! (nft-get-owner? consent-nft token-id) ERR-TOKEN-NOT-FOUND))
        (consent-data (unwrap! (map-get? consent-metadata token-id) ERR-TOKEN-NOT-FOUND))
        (current-block stacks-block-height)
    )
        (asserts! (is-eq tx-sender token-owner) ERR-NOT-TOKEN-OWNER)
        (asserts! (< current-block (get expires-at consent-data)) ERR-CONSENT-EXPIRED)
        (asserts! (not (get is-active consent-data)) ERR-ALREADY-CONSENTED)
        
        (map-set consent-metadata token-id (merge consent-data {
            is-active: true,
            granted-at: current-block
        }))
        
        (add-to-consent-history token-id "GRANTED" tx-sender none)
        (ok true)
    )
)

;; Patient revokes consent
(define-public (revoke-consent (token-id uint))
    (let (
        (token-owner (unwrap! (nft-get-owner? consent-nft token-id) ERR-TOKEN-NOT-FOUND))
        (consent-data (unwrap! (map-get? consent-metadata token-id) ERR-TOKEN-NOT-FOUND))
        (current-block stacks-block-height)
    )
        (asserts! (is-eq tx-sender token-owner) ERR-NOT-TOKEN-OWNER)
        (asserts! (get is-active consent-data) ERR-CONSENT-INACTIVE)
        
        (map-set consent-metadata token-id (merge consent-data {
            is-active: false
        }))
        
        (add-to-consent-history token-id "REVOKED" tx-sender none)
        (ok true)
    )
)

;; Validate consent (used by healthcare providers)
(define-read-only (validate-consent (token-id uint))
    (match (map-get? consent-metadata token-id)
        consent-data 
        (let ((current-block stacks-block-height))
            (ok (and 
                (get is-active consent-data)
                (< current-block (get expires-at consent-data))
            ))
        )
        ERR-TOKEN-NOT-FOUND
    )
)

;; Emergency override (for critical situations)
(define-public (emergency-override (token-id uint) (reason (string-ascii 200)))
    (let (
        (consent-data (unwrap! (map-get? consent-metadata token-id) ERR-TOKEN-NOT-FOUND))
        (current-block stacks-block-height)
    )
        (asserts! (or 
            (is-eq tx-sender (var-get contract-owner))
            (default-to false (map-get? authorized-providers tx-sender))
        ) ERR-UNAUTHORIZED)
        
        (map-set emergency-overrides token-id {
            override-by: tx-sender,
            override-reason: reason,
            timestamp: current-block,
            original-consent-status: (get is-active consent-data)
        })
        
        (add-to-consent-history token-id "EMERGENCY_OVERRIDE" tx-sender (some reason))
        (ok true)
    )
)

;; Update patient preferences
(define-public (set-patient-preferences 
    (auto-expire-days uint)
    (require-explicit-consent bool)
    (allow-emergency-override bool))
    (begin
        (map-set patient-preferences tx-sender {
            auto-expire-days: auto-expire-days,
            require-explicit-consent: require-explicit-consent,
            allow-emergency-override: allow-emergency-override
        })
        (ok true)
    )
)

;; Query Functions
;; Get consent details
(define-read-only (get-consent-details (token-id uint))
    (map-get? consent-metadata token-id)
)

;; Get consent history
(define-read-only (get-consent-history (token-id uint))
    (map-get? consent-history token-id)
)

;; Get patient preferences
(define-read-only (get-patient-preferences (patient principal))
    (map-get? patient-preferences patient)
)

;; Get emergency override info
(define-read-only (get-emergency-override (token-id uint))
    (map-get? emergency-overrides token-id)
)

;; Check if provider is authorized
(define-read-only (is-provider-authorized (provider principal))
    (default-to false (map-get? authorized-providers provider))
)

;; Get consent status summary
(define-read-only (get-consent-status (token-id uint))
    (match (map-get? consent-metadata token-id)
        consent-data (ok {
            is-valid: (unwrap-panic (validate-consent token-id)),
            is-active: (get is-active consent-data),
            expires-at: (get expires-at consent-data),
            patient: (get patient consent-data),
            provider: (get provider consent-data)
        })
        ERR-TOKEN-NOT-FOUND
    )
)

;; Private Functions
;; Add entry to consent history
(define-private (add-to-consent-history 
    (token-id uint) 
    (action (string-ascii 20)) 
    (actor principal) 
    (metadata (optional (string-ascii 500))))
    (let (
        (current-history (default-to (list) (map-get? consent-history token-id)))
        (new-entry {
            action: action,
            timestamp: stacks-block-height,
            actor: actor,
            metadata: metadata
        })
        (updated-history (unwrap-panic (as-max-len? (append current-history new-entry) u50)))
    )
        (map-set consent-history token-id updated-history)
        true
    )
)
