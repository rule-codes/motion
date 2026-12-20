public import NIST_FIPS_180_4

extension Motion.Take.Written {
    struct Entry: Sendable {
        let offset: UInt64
        let length: UInt64
        let digest: NIST.FIPS.`180`.`4`.Digest
    }
}
