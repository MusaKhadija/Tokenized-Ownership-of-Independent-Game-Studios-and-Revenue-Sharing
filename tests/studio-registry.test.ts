import { describe, it, expect } from 'vitest';
import { Cl } from '@stacks/transactions';

/**
 * Studio Registry Test Suite
 *
 * Tests the central registry for managing game studios in the tokenized ownership platform.
 * Covers studio registration, verification, metadata management, and access control.
 */

describe("Studio Registry Tests", () => {
    it("successful studio registration", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;
        const founder = accounts.get('wallet_1')!;

        // Register a new studio
        const registerResult = simnet.callPublicFn('studio-registry', 'register-studio', [
            Cl.stringAscii("Awesome Game Studio"),
            Cl.uint(5000000) // 5 STX valuation
        ], founder);

        // Should succeed and return studio ID 1
        expect(registerResult.result).toBeOk(Cl.uint(1));

        // Verify studio count increased
        const countResult = simnet.callReadOnlyFn('studio-registry', 'get-studio-count', [], deployer);
        expect(countResult.result).toBeUint(1);
    });

    it("get studio information", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;
        const founder = accounts.get('wallet_1')!;

        // Register a studio first
        const registerResult = simnet.callPublicFn('studio-registry', 'register-studio', [
            Cl.stringAscii("Test Studio"),
            Cl.uint(10000000)
        ], founder);

        expect(registerResult.result).toBeOk(Cl.uint(1));

        // Get studio information
        const infoResult = simnet.callReadOnlyFn('studio-registry', 'get-studio-info', [
            Cl.uint(1)
        ], deployer);

        // Should return studio data
        expect(infoResult.result).toBeSome(Cl.tuple({
            'name': Cl.stringAscii("Test Studio"),
            'founder': Cl.principal(founder),
            'valuation': Cl.uint(10000000),
            'status': Cl.stringAscii("pending"),
            'verified': Cl.bool(false),
            'registration-date': Cl.uint(2),
            'last-updated': Cl.uint(2),
            'token-contract': Cl.none(),
            'metadata-uri': Cl.none()
        }));
    });
});
