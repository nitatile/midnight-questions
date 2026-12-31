// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {GoodBuildContext} from "./goodbuild/GoodBuildContext.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

error AlreadySetUp();
error NotForThisWallet();
error CheckTheDetails();
error NotOpenRightNow();
error AlreadyDone();
error NothingToCollect();

abstract contract StudioApp is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;

    IERC20 public immutable gd;
    /// The person this app belongs to: their own wallet, passed in, because GoodBuild's daily contract deploys it.
    address public publisher;
    /// G$ this app holds for people. Never more than its balance.
    uint256 public held;

    event MoneyIn(address indexed from, uint256 amount);
    event MoneyOut(address indexed to, uint256 amount);

    constructor(IERC20 gd_, address publisher_) {
        gd = gd_;
        if (publisher_ != address(0)) _start(publisher_);
    }

    /// Runs only while a pointer to the master is being created: a contract has no code until its creation ends.
    function setUp(address publisher_) external {
        if (address(this).code.length != 0 || publisher_ == address(0)) revert AlreadySetUp();
        _start(publisher_);
    }

    function _start(address publisher_) private {
        publisher = publisher_;
        _begin();
    }

    function _begin() internal virtual {}

    modifier onlyPublisher() {
        if (_msgSender() != publisher) revert NotForThisWallet();
        _;
    }

    function _take(uint256 amount) internal {
        if (amount == 0) revert CheckTheDetails();
        held += amount;
        emit MoneyIn(_msgSender(), amount);
        gd.safeTransferFrom(_msgSender(), address(this), amount);
    }

    function _give(address to, uint256 amount) internal {
        if (amount == 0) return;
        held -= amount;
        emit MoneyOut(to, amount);
        gd.safeTransfer(to, amount);
    }

    function _words(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 96) revert CheckTheDetails();
    }

    /// Longer writing: a page, a pitch, a message.
    function _long(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 280) revert CheckTheDetails();
    }

    /// Which records a page holds, newest first: the place after its newest one, and how many it has.
    function _page(uint256 count, uint256 back, uint256 size) internal pure returns (uint256 top, uint256 shown) {
        top = back > count / size ? 0 : count - back * size;
        shown = _min(top, size);
    }

    function _pages(uint256 count, uint256 size) internal pure returns (uint256) { return count == 0 ? 1 : (count + size - 1) / size; }

    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

contract MidnightQuestionsfdac is StudioApp {
    constructor(IERC20 gd_, address publisher_) StudioApp(gd_, publisher_) {}

    struct Session { uint256 id; address host; string title; uint256 started; uint256 answered; uint256 earned; bool ended; }
    struct Question { uint256 id; uint256 session; address by; string text; uint256 ups; uint256 boost; uint8 state; bool upped; uint256 mine; }
    struct Look { uint256 time; uint256 sessions; uint256 answered; Session session; Question[] questions; Question[] owed; }

    uint256 public answered;
    Session[] private sessions;
    Question[] private questions;
    mapping(uint256 => uint256[]) private asked;
    mapping(uint256 => mapping(address => bool)) private upped;
    mapping(uint256 => mapping(address => uint256)) public boostOf;
    mapping(address => uint256[]) private boostedBy;

    function openSession(string calldata title) external {
        if (sessions.length != 0 && _live(sessions.length - 1)) revert NotOpenRightNow();
        _words(title);
        sessions.push(Session(sessions.length, _msgSender(), title, block.timestamp, 0, 0, false));
    }

    function _live(uint256 id) private view returns (bool) { return !sessions[id].ended && block.timestamp < sessions[id].started + 1 days; }

    function _now() private view returns (Session storage) {
        if (sessions.length == 0 || !_live(sessions.length - 1)) revert NotOpenRightNow();
        return sessions[sessions.length - 1];
    }

    function ask(string calldata text) external {
        Session storage session = _now();
        if (asked[session.id].length == 60) revert NotOpenRightNow();
        _long(text);
        Question storage question = questions.push();
        (question.id, question.session, question.by, question.text) = (questions.length - 1, session.id, _msgSender(), text);
        (question.ups, upped[question.id][_msgSender()]) = (1, true);
        asked[session.id].push(question.id);
    }

    function _open(uint256 id) private view returns (Question storage) {
        if (id >= questions.length || questions[id].state != 0 || questions[id].session != _now().id) revert NotOpenRightNow();
        return questions[id];
    }

    function up(uint256 id) external {
        Question storage question = _open(id);
        if (upped[id][_msgSender()]) revert AlreadyDone();
        upped[id][_msgSender()] = true;
        ++question.ups;
    }

    function boost(uint256 id, uint256 amount) external nonReentrant {
        Question storage question = _open(id);
        if (boostOf[id][_msgSender()] == 0) boostedBy[_msgSender()].push(id);
        boostOf[id][_msgSender()] += amount;
        question.boost += amount;
        _take(amount);
    }

    function markAnswered(uint256 id) external nonReentrant {
        Question storage question = _open(id);
        Session storage session = sessions[question.session];
        if (session.host != _msgSender()) revert NotForThisWallet();
        question.state = 1;
        ++session.answered;
        ++answered;
        session.earned += question.boost;
        _give(session.host, question.boost);
    }

    function endSession() external {
        Session storage session = _now();
        if (session.host != _msgSender()) revert NotForThisWallet();
        session.ended = true;
    }

    function takeBack(uint256 id) external nonReentrant {
        if (id >= questions.length || questions[id].state != 0 || _live(questions[id].session)) revert NotOpenRightNow();
        uint256 out = boostOf[id][_msgSender()];
        if (out == 0) revert NothingToCollect();
        boostOf[id][_msgSender()] = 0;
        questions[id].boost -= out;
        _give(_msgSender(), out);
    }

    function look(address user) external view returns (Look memory v) {
        v.time = block.timestamp;
        v.sessions = sessions.length;
        v.answered = answered;
        if (sessions.length == 0) return v;
        uint256 last = sessions.length - 1;
        v.session = sessions[last];
        v.session.ended = !_live(last);
        v.questions = _list(asked[last], user);
        uint256[] storage mine = boostedBy[user];
        uint256 size;
        for (uint256 i; i < mine.length; ++i) if (_owed(mine[i], user)) ++size;
        uint256[] memory ids = new uint256[](size);
        for (uint256 i; i < mine.length; ++i) if (_owed(mine[i], user)) ids[--size] = mine[i];
        v.owed = _list(ids, user);
    }

    function _owed(uint256 id, address user) private view returns (bool) { return questions[id].state == 0 && boostOf[id][user] != 0 && !_live(questions[id].session); }

    function _list(uint256[] memory ids, address user) private view returns (Question[] memory list) {
        list = new Question[](ids.length);
        for (uint256 i; i < ids.length; ++i) {
            list[i] = questions[ids[i]];
            list[i].upped = upped[ids[i]][user];
            list[i].mine = boostOf[ids[i]][user];
        }
    }
}
