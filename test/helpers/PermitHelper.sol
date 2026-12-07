// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.30;

import {Test} from "forge-std/Test.sol";
import {ISpritzRouter} from "../../src/interfaces/ISpritzRouter.sol";
import {ERC20PermitMock} from "../../src/test/ERC20PermitMock.sol";

/// @title PermitHelper
/// @notice Helper contract for signing EIP-2612 permits in tests
abstract contract PermitHelper is Test {
    bytes32 internal constant PERMIT_TYPEHASH =
        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)");

    bytes32 internal constant EIP712_DOMAIN_TYPEHASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");

    bytes32 internal constant TOKEN_INTENT_TYPEHASH = keccak256(
        "PayWithTokenOnBehalf(address owner,address token,uint256 amount,bytes32 paymentReference,uint256 nonce,uint256 deadline)"
    );

    bytes32 internal constant SWAP_PARAMS_TYPEHASH = keccak256(
        "SwapPaymentParams(uint8 swapType,address sourceToken,uint256 sourceAmount,uint256 paymentAmount,uint256 deadline,bytes swapData)"
    );

    bytes32 internal constant SWAP_INTENT_TYPEHASH = keccak256(
        "PayWithSwapOnBehalf(address owner,address paymentToken,SwapPaymentParams swap,bytes32 paymentReference,uint256 nonce,uint256 deadline)SwapPaymentParams(uint8 swapType,address sourceToken,uint256 sourceAmount,uint256 paymentAmount,uint256 deadline,bytes swapData)"
    );

    function _routerDigest(address router, bytes32 structHash) internal view returns (bytes32) {
        bytes32 domainSeparator = keccak256(
            abi.encode(EIP712_DOMAIN_TYPEHASH, keccak256("SpritzRouter"), keccak256("1"), block.chainid, router)
        );
        return keccak256(abi.encodePacked("\x19\x01", domainSeparator, structHash));
    }

    /// @dev Owner's EIP-712 authorization for payWithTokenOnBehalf
    function _signTokenIntent(
        address router,
        address owner,
        uint256 ownerPrivateKey,
        address token,
        uint256 amount,
        bytes32 paymentReference,
        uint256 nonce,
        uint256 deadline
    ) internal view returns (ISpritzRouter.OnBehalfAuth memory) {
        return _signIntent(
            router,
            ownerPrivateKey,
            keccak256(abi.encode(TOKEN_INTENT_TYPEHASH, owner, token, amount, paymentReference, nonce, deadline)),
            nonce,
            deadline
        );
    }

    function _signIntent(address router, uint256 ownerPrivateKey, bytes32 structHash, uint256 nonce, uint256 deadline)
        internal
        view
        returns (ISpritzRouter.OnBehalfAuth memory)
    {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, _routerDigest(router, structHash));
        return ISpritzRouter.OnBehalfAuth({nonce: nonce, deadline: deadline, signature: abi.encodePacked(r, s, v)});
    }

    /// @dev Owner's EIP-712 authorization for payWithSwapOnBehalf
    function _signSwapIntent(
        address router,
        address owner,
        uint256 ownerPrivateKey,
        address paymentToken,
        ISpritzRouter.SwapPaymentParams memory swap,
        bytes32 paymentReference,
        uint256 nonce,
        uint256 deadline
    ) internal view returns (ISpritzRouter.OnBehalfAuth memory) {
        return _signIntent(
            router,
            ownerPrivateKey,
            keccak256(
                abi.encode(SWAP_INTENT_TYPEHASH, owner, paymentToken, _hashSwap(swap), paymentReference, nonce, deadline)
            ),
            nonce,
            deadline
        );
    }

    function _hashSwap(ISpritzRouter.SwapPaymentParams memory swap) internal pure returns (bytes32) {
        return keccak256(
            abi.encode(
                SWAP_PARAMS_TYPEHASH,
                swap.swapType,
                swap.sourceToken,
                swap.sourceAmount,
                swap.paymentAmount,
                swap.deadline,
                keccak256(swap.swapData)
            )
        );
    }

    /// @dev Empty authorization (for tests where the attacker has no owner intent)
    function _noAuth() internal view returns (ISpritzRouter.OnBehalfAuth memory) {
        return ISpritzRouter.OnBehalfAuth({nonce: 0, deadline: block.timestamp + 1 hours, signature: ""});
    }

    function _signPermit(
        address token,
        address owner,
        uint256 ownerPrivateKey,
        address spender,
        uint256 value,
        uint256 deadline
    ) internal view returns (ISpritzRouter.PermitData memory) {
        bytes32 structHash = keccak256(
            abi.encode(PERMIT_TYPEHASH, owner, spender, value, ERC20PermitMock(token).nonces(owner), deadline)
        );

        bytes32 DOMAIN_SEPARATOR = ERC20PermitMock(token).DOMAIN_SEPARATOR();
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", DOMAIN_SEPARATOR, structHash));

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPrivateKey, digest);

        return ISpritzRouter.PermitData({deadline: deadline, v: v, r: r, s: s});
    }
}
