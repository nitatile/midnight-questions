// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, Actor} from "@goodbuild/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

interface PaymentObserver { function onFixturePayment() external; }

contract CallbackDollar is ERC20 {
    PaymentObserver private observer;
    uint256 public callbacks;

    constructor() ERC20("Test Dollar", "TEST") {}
    function mint(address to, uint256 amount) external { _mint(to, amount); }
    function observe(PaymentObserver next) external { observer = next; }

    function _update(address from, address to, uint256 amount) internal override {
        super._update(from, to, amount);
        PaymentObserver next = observer;
        if (address(next) != address(0)) {
            delete observer;
            ++callbacks;
            next.onFixturePayment();
        }
    }
}

import {MidnightQuestionsfdac} from "../MidnightQuestionsfdac.sol";

contract MidnightQuestionsfdacTest is Test, PaymentObserver {
    CallbackDollar private gd;
    MidnightQuestionsfdac private app;
    Actor private guest;
    Actor private another;
    bool private nestedBlocked;

    function setUp() public {
        gd = new CallbackDollar();
        app = new MidnightQuestionsfdac(gd, address(this));
        guest = newActor();
        another = newActor();
        gd.mint(address(this), 10000 ether);
        gd.mint(address(guest), 10000 ether);
        gd.approve(address(app), 10000 ether);
        guest.exec(address(app), abi.encodeCall(app.openSession, ("Talk")));
        app.ask("Why?");
    }

    function testExploitUnauthorizedCall() public {
        app.boost(0, 100 ether);
        expectRevert(another, address(app), abi.encodeCall(app.markAnswered, (0)), "only the host answers");
        expectRevert(another, address(app), abi.encodeCall(app.takeBack, (0)), "nothing to take while it's live");
        expectRevert(another, address(app), abi.encodeCall(app.endSession, ()), "only the host ends it");
    }

    function testExploitReentrancy() public {
        gd.observe(this);
        app.boost(0, 100 ether);
        assertEq(gd.callbacks(), 1, "ERC20 observer ran during payment");
        assertTrue(nestedBlocked, "the nested operation was blocked");
        assertEq(app.boostOf(0, address(this)), 100 ether, "boosted once");
    }

    function onFixturePayment() external {
        require(msg.sender == address(gd));
        try app.boost(0, 100 ether) {} catch { nestedBlocked = true; }
    }

    function testOwnerIsTheWalletPassedIn() public {
        assertEq(app.publisher(), address(this), "the wallet passed in is the publisher");
    }

    
}
