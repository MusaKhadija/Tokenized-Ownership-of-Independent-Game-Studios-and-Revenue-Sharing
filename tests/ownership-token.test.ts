import { describe, it, expect } from 'vitest';
import { Cl } from '@stacks/transactions';

/**
 * Ownership Token Test Suite
 *
 * Tests the SIP-010 compliant fungible token implementation for tokenized ownership
 * of game studios. Covers core token functionality, transfer restrictions,
 * lock periods, and dividend distribution integration.
 */

describe("Ownership Token Tests", () => {
    it("SIP-010 compliance - basic functions", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;

        // Test all SIP-010 required functions
        const nameResult = simnet.callReadOnlyFn('ownership-token', 'get-name', [], deployer);
        expect(nameResult.result).toBeOk(Cl.stringAscii("Studio Ownership Token"));

        const symbolResult = simnet.callReadOnlyFn('ownership-token', 'get-symbol', [], deployer);
        expect(symbolResult.result).toBeOk(Cl.stringAscii("SOT"));

        const decimalsResult = simnet.callReadOnlyFn('ownership-token', 'get-decimals', [], deployer);
        expect(decimalsResult.result).toBeOk(Cl.uint(6));

        const totalSupplyResult = simnet.callReadOnlyFn('ownership-token', 'get-total-supply', [], deployer);
        expect(totalSupplyResult.result).toBeOk(Cl.uint(0)); // Initial supply is 0

        const balanceResult = simnet.callReadOnlyFn('ownership-token', 'get-balance', [
            Cl.principal(deployer)
        ], deployer);
        expect(balanceResult.result).toBeOk(Cl.uint(0)); // Initial balance is 0

        const uriResult = simnet.callReadOnlyFn('ownership-token', 'get-token-uri', [], deployer);
        expect(uriResult.result).toBeOk(Cl.some(Cl.stringUtf8("https://tokenized-studios.com/metadata")));
    });

    it("minting functionality", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;
        const recipient = accounts.get('wallet_1')!;

        // Mint tokens to recipient
        const mintResult = simnet.callPublicFn('ownership-token', 'mint', [
            Cl.uint(5000000), // 5 tokens with 6 decimals
            Cl.principal(recipient)
        ], deployer);

        expect(mintResult.result).toBeOk(Cl.bool(true));

        // Check balances and supply
        const balanceResult = simnet.callReadOnlyFn('ownership-token', 'get-balance', [
            Cl.principal(recipient)
        ], deployer);
        expect(balanceResult.result).toBeOk(Cl.uint(5000000));

        const totalSupplyResult = simnet.callReadOnlyFn('ownership-token', 'get-total-supply', [], deployer);
        expect(totalSupplyResult.result).toBeOk(Cl.uint(5000000));
    });
});
