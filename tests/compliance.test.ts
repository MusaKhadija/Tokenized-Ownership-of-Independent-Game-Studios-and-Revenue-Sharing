import { describe, it, expect } from 'vitest';
import { Cl } from '@stacks/transactions';

/**
 * Compliance Contract Test Suite
 *
 * Tests the regulatory compliance framework for the tokenized ownership platform.
 * Covers KYC/AML verification, transfer restrictions, jurisdiction controls,
 * and regulatory reporting requirements.
 */

describe("Compliance Tests", () => {
    it("investor verification process", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;
        const investor = accounts.get('wallet_1')!;

        // Verify an investor
        const verifyResult = simnet.callPublicFn('compliance', 'verify-investor', [
            Cl.principal(investor),
            Cl.uint(2), // Enhanced verification
            Cl.stringAscii("US"),
            Cl.uint(52560), // ~1 year in blocks
            Cl.bool(true), // Accredited
            Cl.bool(false) // Not institutional
        ], deployer);

        expect(verifyResult.result).toBeOk(Cl.bool(true));

        // Check verification status
        const statusResult = simnet.callReadOnlyFn('compliance', 'is-investor-verified', [
            Cl.principal(investor)
        ], deployer);

        expect(statusResult.result).toBeBool(true);

        // Get verification details
        const detailsResult = simnet.callReadOnlyFn('compliance', 'get-investor-verification', [
            Cl.principal(investor)
        ], deployer);

        expect(detailsResult.result).toBeSome(Cl.tuple({
            'verification-level': Cl.uint(2),
            'jurisdiction': Cl.stringAscii("US"),
            'accredited': Cl.bool(true),
            'institutional': Cl.bool(false),
            'verification-date': Cl.uint(2),
            'expiry-date': Cl.uint(52562),
            'verified-by': Cl.principal(deployer)
        }));
    });

    it("transfer eligibility checking", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;
        const investor1 = accounts.get('wallet_1')!;
        const investor2 = accounts.get('wallet_2')!;
        const unverified = accounts.get('wallet_3')!;

        // Verify both investors
        simnet.callPublicFn('compliance', 'verify-investor', [
            Cl.principal(investor1),
            Cl.uint(1), // Basic verification
            Cl.stringAscii("US"),
            Cl.uint(52560),
            Cl.bool(false),
            Cl.bool(false)
        ], deployer);

        simnet.callPublicFn('compliance', 'verify-investor', [
            Cl.principal(investor2),
            Cl.uint(2), // Enhanced verification
            Cl.stringAscii("CA"),
            Cl.uint(52560),
            Cl.bool(true),
            Cl.bool(false)
        ], deployer);

        // Check transfer eligibility between verified investors
        const eligibleResult = simnet.callReadOnlyFn('compliance', 'is-transfer-eligible', [
            Cl.principal(investor1),
            Cl.principal(investor2),
            Cl.uint(1000000) // 1 token
        ], deployer);

        expect(eligibleResult.result).toBeBool(true);

        // Check transfer eligibility with unverified investor
        const ineligibleResult = simnet.callReadOnlyFn('compliance', 'is-transfer-eligible', [
            Cl.principal(investor1),
            Cl.principal(unverified),
            Cl.uint(1000000)
        ], deployer);

        expect(ineligibleResult.result).toBeBool(false);
    });
});
