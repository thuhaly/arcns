// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {ArcNS} from "../src/ArcNS.sol";
import {MockUSDC} from "../src/MockUSDC.sol";

contract ArcNSTest is Test {
    ArcNS public arcns;
    MockUSDC public usdc;

    address public owner = address(0x100);
    address public alice = address(0x200);
    address public bob = address(0x300);
    address public feeRecipient = address(0x400);

    uint256 constant REG_FEE = 5 * 1e6;    // 5 USDC
    uint256 constant YEARLY_FEE = 2 * 1e6; // 2 USDC/year

    function setUp() public {
        vm.startPrank(owner);
        usdc = new MockUSDC();
        arcns = new ArcNS(address(usdc), REG_FEE, YEARLY_FEE);
        vm.stopPrank();

        // Fund test users with USDC
        usdc.mint(alice, 1000 * 1e6);
        usdc.mint(bob, 1000 * 1e6);
    }

    // ═══════════════════════════════════════════
    //  Registration
    // ═══════════════════════════════════════════

    function testRegister() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);

        uint256 tokenId = arcns.register("alice", alice, 1);
        assertEq(tokenId, 1);

        (address domOwner, uint256 expires,, uint256 tokId) = arcns.domainInfo("alice");
        assertEq(domOwner, alice);
        assertApproxEqAbs(expires, block.timestamp + 365 days, 1);
        assertEq(tokId, 1);

        assertFalse(arcns.available("alice"));
        assertEq(arcns.totalSupply(), 1);
    }

    function testRegister_MultiYear() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + (YEARLY_FEE * 3));

        arcns.register("alice", alice, 3);
        (, uint256 expires,,) = arcns.domainInfo("alice");
        assertApproxEqAbs(expires, block.timestamp + (3 * 365 days), 2);
    }

    function testRegister_RevertIfAlreadyRegistered() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);

        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        vm.expectRevert(ArcNS.NameNotAvailable.selector);
        arcns.register("alice", alice, 1);
    }

    function testRegister_RevertInvalidName_TooShort() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        vm.expectRevert(abi.encodeWithSelector(ArcNS.InvalidName.selector, "too short (min 3)"));
        arcns.register("ab", alice, 1);
    }

    function testRegister_RevertInvalidName_TooLong() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        vm.expectRevert(abi.encodeWithSelector(ArcNS.InvalidName.selector, "too long (max 63)"));
        arcns.register("abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijklm", alice, 1);
    }

    function testRegister_RevertInvalidName_UpperCase() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        vm.expectRevert(abi.encodeWithSelector(ArcNS.InvalidName.selector, "only lowercase a-z, 0-9, -"));
        arcns.register("Alice", alice, 1);
    }

    function testRegister_RevertInvalidName_StartHyphen() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        vm.expectRevert(abi.encodeWithSelector(ArcNS.InvalidName.selector, "cannot start or end with hyphen"));
        arcns.register("-alice", alice, 1);
    }

    function testRegister_RevertInvalidName_EndHyphen() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        vm.expectRevert(abi.encodeWithSelector(ArcNS.InvalidName.selector, "cannot start or end with hyphen"));
        arcns.register("alice-", alice, 1);
    }

    function testRegister_RevertInvalidDuration() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + (YEARLY_FEE * 11));
        vm.expectRevert(ArcNS.InvalidDuration.selector);
        arcns.register("alice", alice, 11);
    }

    // ═══════════════════════════════════════════
    //  Renewal
    // ═══════════════════════════════════════════

    function testRenew() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        uint256 start = block.timestamp;
        arcns.register("alice", alice, 1);

        // Fast forward to near expiry
        vm.warp(start + 360 days);

        uint256 fee = YEARLY_FEE * 2;
        usdc.approve(address(arcns), fee);
        arcns.renew("alice", 2);

        (, uint256 expires,,) = arcns.domainInfo("alice");
        // Expiry extends from original expiry (start + 365 days) + 2 more years
        uint256 expected = start + 365 days + (2 * 365 days);
        assertApproxEqAbs(expires, expected, 2);
    }

    function testRenew_RevertNotOwner() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);
        vm.stopPrank();

        vm.startPrank(bob);
        usdc.approve(address(arcns), YEARLY_FEE);
        vm.expectRevert(ArcNS.NotOwner.selector);
        arcns.renew("alice", 1);
    }

    // ═══════════════════════════════════════════
    //  Resolver: Set Address
    // ═══════════════════════════════════════════

    function testSetAddrAndResolve() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);

        arcns.setAddr("alice", bob);
        assertEq(arcns.resolve("alice"), bob);
    }

    function testResolve_ReturnsZeroIfNotSet() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);
        assertEq(arcns.resolve("alice"), address(0));
    }

    function testResolve_ReturnsZeroIfExpired() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);
        arcns.setAddr("alice", bob);

        vm.warp(block.timestamp + 366 days);
        assertEq(arcns.resolve("alice"), address(0));
    }

    // ═══════════════════════════════════════════
    //  Text Records
    // ═══════════════════════════════════════════

    function testSetAndGetText() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);

        arcns.setText("alice", "email", "alice@example.com");
        arcns.setText("alice", "url", "https://alice.dev");

        assertEq(arcns.getText("alice", "email"), "alice@example.com");
        assertEq(arcns.getText("alice", "url"), "https://alice.dev");
    }

    function testGetTextKeys() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);

        arcns.setText("alice", "email", "alice@example.com");
        arcns.setText("alice", "twitter", "@alice");

        string[] memory keys = arcns.getTextKeys("alice");
        assertEq(keys.length, 2);
        assertEq(keys[0], "email");
        assertEq(keys[1], "twitter");
    }

    function testSetText_RevertNotOwner() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);
        vm.stopPrank();

        vm.startPrank(bob);
        vm.expectRevert(ArcNS.NotOwner.selector);
        arcns.setText("alice", "key", "value");
    }

    // ═══════════════════════════════════════════
    //  Transfer
    // ═══════════════════════════════════════════

    function testTransferDomain() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        uint256 tokenId = arcns.register("alice", alice, 1);

        arcns.transferDomain("alice", bob);
        vm.stopPrank();

        assertEq(arcns.ownerOf(tokenId), bob);
        (address domOwner,,,) = arcns.domainInfo("alice");
        assertEq(domOwner, bob);

        // Bob can now manage the domain
        vm.startPrank(bob);
        arcns.setAddr("alice", alice);
        assertEq(arcns.resolve("alice"), alice);
    }

    function testTransferDomain_RevertNotOwner() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);
        vm.stopPrank();

        vm.startPrank(bob);
        vm.expectRevert(ArcNS.NotOwner.selector);
        arcns.transferDomain("alice", bob);
    }

    // ═══════════════════════════════════════════
    //  Name Validation (valid names)
    // ═══════════════════════════════════════════

    function testRegister_ValidHyphenated() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("my-domain", alice, 1);
        assertTrue(arcns.isOwner("my-domain", alice));
    }

    function testRegister_ValidNumeric() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("web3", alice, 1);
        assertTrue(arcns.isOwner("web3", alice));
    }

    // ═══════════════════════════════════════════
    //  Namehash
    // ═══════════════════════════════════════════

    function testNamehash() public view {
        bytes32 h1 = arcns.namehash("alice");
        bytes32 h2 = arcns.namehash("alice");
        assertEq(h1, h2);

        bytes32 h3 = arcns.namehash("bob");
        assertTrue(h1 != h3);
    }

    // ═══════════════════════════════════════════
    //  Is Owner
    // ═══════════════════════════════════════════

    function testIsOwner() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);

        assertTrue(arcns.isOwner("alice", alice));
        assertFalse(arcns.isOwner("alice", bob));
    }

    // ═══════════════════════════════════════════
    //  Registration with different owners
    // ═══════════════════════════════════════════

    function testRegister_ForAnotherAddress() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("gift", bob, 1);
        vm.stopPrank();

        assertTrue(arcns.isOwner("gift", bob));
    }

    // ═══════════════════════════════════════════
    //  Admin: Fees
    // ═══════════════════════════════════════════

    function testSetFees() public {
        vm.startPrank(owner);
        arcns.setFees(10 * 1e6, 5 * 1e6);
        vm.stopPrank();

        // Now register with new fees
        vm.startPrank(alice);
        usdc.approve(address(arcns), 10 * 1e6 + (5 * 1e6));
        arcns.register("newname", alice, 1);
        assertTrue(arcns.isOwner("newname", alice));
    }

    function testSetFees_RevertNotOwner() public {
        vm.startPrank(alice);
        vm.expectRevert();
        arcns.setFees(10 * 1e6, 5 * 1e6);
    }

    // ═══════════════════════════════════════════
    //  Admin: Withdraw Fees
    // ═══════════════════════════════════════════

    function testWithdrawFees() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);
        vm.stopPrank();

        uint256 contractBalance = usdc.balanceOf(address(arcns));
        assertEq(contractBalance, REG_FEE + YEARLY_FEE);

        uint256 prevBalance = usdc.balanceOf(feeRecipient);

        vm.startPrank(owner);
        arcns.withdrawFees(feeRecipient);
        vm.stopPrank();

        assertEq(usdc.balanceOf(address(arcns)), 0);
        assertEq(usdc.balanceOf(feeRecipient), prevBalance + REG_FEE + YEARLY_FEE);
    }

    // ═══════════════════════════════════════════
    //  Available / Grace Period
    // ═══════════════════════════════════════════

    function testAvailable_TrueAfterGracePeriod() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), REG_FEE + YEARLY_FEE);
        arcns.register("alice", alice, 1);
        vm.stopPrank();

        // During grace period: still not available
        vm.warp(block.timestamp + 366 days);
        assertFalse(arcns.available("alice"));

        // After grace period: available
        vm.warp(block.timestamp + 91 days);
        assertTrue(arcns.available("alice"));
    }

    function testAvailable_TrueForNew() public view {
        assertTrue(arcns.available("newname"));
    }

    // ═══════════════════════════════════════════
    //  Total Supply
    // ═══════════════════════════════════════════

    function testTotalSupply_MultipleRegistrations() public {
        vm.startPrank(alice);
        usdc.approve(address(arcns), (REG_FEE + YEARLY_FEE) * 3);

        arcns.register("aaaa", alice, 1);
        arcns.register("bbbb", alice, 1);
        arcns.register("cccc", alice, 1);

        assertEq(arcns.totalSupply(), 3);
    }
}
