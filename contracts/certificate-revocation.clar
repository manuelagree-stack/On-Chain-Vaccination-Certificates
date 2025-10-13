(define-data-var next-revocation-id uint u1)

(define-map revoked-certificates uint {
    revocation-id: uint,
    revoked-at: uint,
    revoked-by: principal,
    reason: (string-ascii 200),
    batch-revocation-id: (optional uint)
})

(define-map batch-revocations uint {
    revoked-at: uint,
    revoked-by: principal,
    reason: (string-ascii 200),
    certificate-count: uint
})

(define-constant ERR_BATCH_EMPTY (err u200))
(define-constant ERR_CERTIFICATE_ALREADY_REVOKED (err u201))
(define-constant ERR_CERTIFICATE_NOT_FOUND (err u101))
(define-constant ERR_INVALID_BATCH_SIZE (err u202))
(define-constant ERR_NOT_AUTHORIZED (err u100))

(define-public (revoke-certificate-batch 
    (certificate-ids (list 100 uint))
    (reason (string-ascii 200)))
    (let (
        (batch-id (var-get next-revocation-id))
        (current-block stacks-block-height)
    )
        (asserts! (> (len certificate-ids) u0) ERR_BATCH_EMPTY)
        (asserts! (<= (len certificate-ids) u100) ERR_INVALID_BATCH_SIZE)
        (asserts! (or 
            (is-eq tx-sender (contract-call? .On-Chain-Vaccination-Certificates get-contract-owner))
            (contract-call? .On-Chain-Vaccination-Certificates is-authorized-issuer tx-sender)
        ) ERR_NOT_AUTHORIZED)
        
        (map-set batch-revocations batch-id {
            revoked-at: current-block,
            revoked-by: tx-sender,
            reason: reason,
            certificate-count: (len certificate-ids)
        })
        
        (try! (fold revoke-single-certificate certificate-ids (ok batch-id)))
        (var-set next-revocation-id (+ batch-id u1))
        (ok batch-id)
    )
)

(define-private (revoke-single-certificate (certificate-id uint) (batch-result (response uint uint)))
    (match batch-result
        batch-id (let (
            (revocation-id (var-get next-revocation-id))
            (current-block stacks-block-height)
        )
            (asserts! (is-none (map-get? revoked-certificates certificate-id)) ERR_CERTIFICATE_ALREADY_REVOKED)
            (asserts! (is-some (contract-call? .On-Chain-Vaccination-Certificates get-certificate-data certificate-id)) ERR_CERTIFICATE_NOT_FOUND)
            
            (map-set revoked-certificates certificate-id {
                revocation-id: revocation-id,
                revoked-at: current-block,
                revoked-by: tx-sender,
                reason: "Batch revocation",
                batch-revocation-id: (some batch-id)
            })
            (var-set next-revocation-id (+ revocation-id u1))
            (ok batch-id)
        )
        error-val (err error-val)
    )
)

(define-read-only (is-certificate-revoked (certificate-id uint))
    (is-some (map-get? revoked-certificates certificate-id))
)

(define-read-only (get-revocation-info (certificate-id uint))
    (map-get? revoked-certificates certificate-id)
)

(define-read-only (get-batch-revocation-info (batch-id uint))
    (map-get? batch-revocations batch-id)
)

(define-read-only (verify-certificate-with-revocation (certificate-id uint))
    (match (contract-call? .On-Chain-Vaccination-Certificates verify-certificate certificate-id)
        verification-result (let (
            (is-revoked (is-certificate-revoked certificate-id))
        )
            (ok (merge verification-result {
                revoked: is-revoked,
                valid: (and (get valid verification-result) (not is-revoked))
            }))
        )
        error-val (err error-val)
    )
)
