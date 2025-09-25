import { describe, it, expect } from 'vitest';
import { Cl } from '@stacks/transactions';

/**
 * SIP-010 Trait Test Suite
 *
 * Tests the SIP-010 fungible token standard trait definition.
 * Since this is a trait definition only, we test it through the
 * ownership-token contract that implements it.
 */

describe("SIP-010 Trait Tests", () => {
    it("ownership-token implements all required functions", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;

        // Test that the ownership-token contract implements the SIP-010 trait
        const getName = simnet.callReadOnlyFn('ownership-token', 'get-name', [], deployer);
        const getSymbol = simnet.callReadOnlyFn('ownership-token', 'get-symbol', [], deployer);
        const getDecimals = simnet.callReadOnlyFn('ownership-token', 'get-decimals', [], deployer);
        const getTotalSupply = simnet.callReadOnlyFn('ownership-token', 'get-total-supply', [], deployer);
        const getBalance = simnet.callReadOnlyFn('ownership-token', 'get-balance', [Cl.principal(deployer)], deployer);
        const getTokenUri = simnet.callReadOnlyFn('ownership-token', 'get-token-uri', [], deployer);

        // Verify all trait functions are implemented and return expected types
        expect(getName.result).toBeOk(Cl.stringAscii("Studio Ownership Token"));
        expect(getSymbol.result).toBeOk(Cl.stringAscii("SOT"));
        expect(getDecimals.result).toBeOk(Cl.uint(6));
        expect(getTotalSupply.result).toBeOk(Cl.uint(0));
        expect(getBalance.result).toBeOk(Cl.uint(0));
        expect(getTokenUri.result).toBeOk(Cl.some(Cl.stringUtf8("https://tokenized-studios.com/metadata")));
    });

    it("transfer function signature validation", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;
        const wallet1 = accounts.get('wallet_1')!;

        // First mint some tokens to test transfer
        const mintResult = simnet.callPublicFn('ownership-token', 'mint', [
            Cl.uint(1000000), // 1 token with 6 decimals
            Cl.principal(deployer)
        ], deployer);

        expect(mintResult.result).toBeOk(Cl.bool(true));

        // Test transfer function with all required parameters
        const transferResult = simnet.callPublicFn('ownership-token', 'transfer', [
            Cl.uint(500000), // 0.5 tokens
            Cl.principal(deployer),
            Cl.principal(wallet1),
            Cl.none() // memo
        ], deployer);

        // Transfer should fail due to compliance restrictions, but function signature should be valid
        expect(transferResult.result).toBeErr(Cl.uint(3003));
    });

    it("all functions return response types", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;

        // Test that all trait functions return proper response types
        const getName = simnet.callReadOnlyFn('ownership-token', 'get-name', [], deployer);
        const getSymbol = simnet.callReadOnlyFn('ownership-token', 'get-symbol', [], deployer);
        const getDecimals = simnet.callReadOnlyFn('ownership-token', 'get-decimals', [], deployer);
        const getTotalSupply = simnet.callReadOnlyFn('ownership-token', 'get-total-supply', [], deployer);
        const getBalance = simnet.callReadOnlyFn('ownership-token', 'get-balance', [Cl.principal(deployer)], deployer);
        const getTokenUri = simnet.callReadOnlyFn('ownership-token', 'get-token-uri', [], deployer);

        // All functions should return ok responses
        expect(getName.result).toBeOk(Cl.stringAscii("Studio Ownership Token"));
        expect(getSymbol.result).toBeOk(Cl.stringAscii("SOT"));
        expect(getDecimals.result).toBeOk(Cl.uint(6));
        expect(getTotalSupply.result).toBeOk(Cl.uint(0));
        expect(getBalance.result).toBeOk(Cl.uint(0));
        expect(getTokenUri.result).toBeOk(Cl.some(Cl.stringUtf8("https://tokenized-studios.com/metadata")));
    });

    it("balance queries work correctly", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;
        const wallet1 = accounts.get('wallet_1')!;

        // Check initial balances are zero
        const initialDeployerBalance = simnet.callReadOnlyFn('ownership-token', 'get-balance', [Cl.principal(deployer)], deployer);
        const initialWallet1Balance = simnet.callReadOnlyFn('ownership-token', 'get-balance', [Cl.principal(wallet1)], deployer);

        expect(initialDeployerBalance.result).toBeOk(Cl.uint(0));
        expect(initialWallet1Balance.result).toBeOk(Cl.uint(0));

        // Mint tokens to deployer
        const mintResult = simnet.callPublicFn('ownership-token', 'mint', [
            Cl.uint(2000000), // 2 tokens
            Cl.principal(deployer)
        ], deployer);

        expect(mintResult.result).toBeOk(Cl.bool(true));

        // Check balances after minting
        const afterMintDeployerBalance = simnet.callReadOnlyFn('ownership-token', 'get-balance', [Cl.principal(deployer)], deployer);
        const afterMintWallet1Balance = simnet.callReadOnlyFn('ownership-token', 'get-balance', [Cl.principal(wallet1)], deployer);
        const totalSupply = simnet.callReadOnlyFn('ownership-token', 'get-total-supply', [], deployer);

        expect(afterMintDeployerBalance.result).toBeOk(Cl.uint(2000000));
        expect(afterMintWallet1Balance.result).toBeOk(Cl.uint(0));
        expect(totalSupply.result).toBeOk(Cl.uint(2000000));
    });

    it("token metadata is consistent", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;

        // Test token metadata consistency
        const getName = simnet.callReadOnlyFn('ownership-token', 'get-name', [], deployer);
        const getSymbol = simnet.callReadOnlyFn('ownership-token', 'get-symbol', [], deployer);
        const getDecimals = simnet.callReadOnlyFn('ownership-token', 'get-decimals', [], deployer);
        const getTokenUri = simnet.callReadOnlyFn('ownership-token', 'get-token-uri', [], deployer);

        // Verify metadata values match expected constants
        expect(getName.result).toBeOk(Cl.stringAscii("Studio Ownership Token"));
        expect(getSymbol.result).toBeOk(Cl.stringAscii("SOT"));
        expect(getDecimals.result).toBeOk(Cl.uint(6));
        expect(getTokenUri.result).toBeOk(Cl.some(Cl.stringUtf8("https://tokenized-studios.com/metadata")));
    });

    it("error handling in transfer function", () => {
        const accounts = simnet.getAccounts();
        const deployer = accounts.get('deployer')!;
        const wallet1 = accounts.get('wallet_1')!;

        // Test transfer with insufficient balance
        const transferResult = simnet.callPublicFn('ownership-token', 'transfer', [
            Cl.uint(1000000), // 1 token
            Cl.principal(deployer),
            Cl.principal(wallet1),
            Cl.none()
        ], deployer);

        // Should fail with token locked error (insufficient balance)
        expect(transferResult.result).toBeErr(Cl.uint(3004));

        // Test transfer with zero amount
        const zeroTransferResult = simnet.callPublicFn('ownership-token', 'transfer', [
            Cl.uint(0),
            Cl.principal(deployer),
            Cl.principal(wallet1),
            Cl.none()
        ], deployer);

        // Should fail with invalid amount error
        expect(zeroTransferResult.result).toBeErr(Cl.uint(3005)); // ERR-INVALID-AMOUNT
    });
});
