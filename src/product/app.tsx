import type { Address } from "viem";
import { MessagesSquare } from "lucide-react";
import { MidnightQuestionsfdacAbi, MidnightQuestionsfdacAddress } from "../contracts";
import { chain, publicClient } from "../lib/chain";
import { G, P, T, gd, left, many, same, who, SendLink, type Ctx, type Product, type View } from "../studio/kit";

const address = MidnightQuestionsfdacAddress[chain.id];
const load = (user: Address) => publicClient.readContract({ address: address!, abi: MidnightQuestionsfdacAbi, functionName: "look", args: [user], authorizationList: undefined });
type Data = Awaited<ReturnType<typeof load>>;
const question = (id: number, n: number, text: string, ups: number, boost: number, state = 0) => ({ id: BigInt(id), session: 4n, by: P(n), text, ups: BigInt(ups), boost: G(boost), state, upped: false, mine: 0n });
const sample: Data = { time: T, sessions: 5n, answered: 41n, session: { id: 4n, host: P(9), title: "Building in public, with Tolu", started: T - 1500n, answered: 6n, earned: G(420), ended: false }, questions: [question(40, 2, "How did you find your first ten users?", 34, 150), question(41, 1, "What would you do differently?", 21, 0), question(42, 3, "When did you know it was working?", 18, 60), question(39, 4, "How long did version one take?", 29, 40, 1)], owed: [] };

function view({ d, me, now }: Ctx<Data>): View {
  const s = d.session, live = d.sessions > 0n && !s.ended, host = live && same(s.host, me), open = d.questions.filter((q) => q.state === 0).sort((a, b) => Number(b.ups - a.ups) || Number(b.boost - a.boost)), top = open[0], most = Math.max(1, Number(top?.ups ?? 1)), owed = d.owed[0];
  return {
    scene: <div className="stage-q"><small className={live ? "live" : ""}>{live ? "Live: " + s.title : d.sessions ? "Session over" : "Not live yet"}</small><p>{live && top ? top.text : live ? "Ask the first question" : "What does the room want to know?"}</p><div className="up"><i style={{ width: (live && top ? 40 + Number(top.ups) / most * 90 : 30) + "px" }} />{live && top ? many(top.ups, "person wants", "people want") + " this" : "The top question shows here"}</div></div>,
    stats: [["Waiting", String(open.length)], ["Answered", String(s.answered)], [host ? "You’ve earned" : "Boosts", gd(host ? s.earned : open.reduce((n, q) => n + q.boost, 0n))]],
    title: owed ? "A boost is yours again" : !live ? "Open the floor" : host ? (top ? "Up next" : "Waiting for questions") : "Ask something real", text: owed ? "“" + owed.text + "” wasn’t answered, so your G$ comes back." : !live ? "Start a session, then put the link where everyone can see it." : host ? (top ? "Answer out loud, then mark it done to collect its boost." : "Share the link with the room.") : "Tap the questions you want answered. The top one goes first.",
    acts: [owed && { label: "Take back " + gd(owed.mine), done: "Back in your wallet", method: "takeBack", args: () => [owed.id] }, !live && { label: "Go live", done: "The floor is open", method: "openSession", fields: [{ key: "title", label: "What’s the session?", kind: "text", hint: "Building in public, with Tolu" }], args: (f) => [f.text("title")] }, host && top && { label: "Mark the top one answered", done: "Answered", method: "markAnswered", args: () => [top.id] }, live && !host && { label: "Ask a question", done: "It’s in the room", method: "ask", fields: [{ key: "text", label: "What do you want to know?", kind: "long", hint: "How did you find your first ten users?" }], args: (f) => [f.long("text")] }, host && { label: "End the session", done: "That’s a wrap", method: "endSession", say: "Boosts on unanswered questions go back to their senders." }],
    extra: host && <section className="panel"><h2>Fill the room</h2><p>Ends by itself in {left(s.started + 86400n, now)}.</p><SendLink label="Send the link" text={"Ask me anything: " + s.title} url={location.href.split("#")[0]} /></section>,
    list: { title: "Questions", empty: "Nothing yet. Someone has to go first.", cards: [...open, ...d.questions.filter((q) => q.state)].map((q) => ({ id: String(q.id), title: q.text, value: many(q.ups, "vote"), tag: q.state ? "Answered" : q.boost ? gd(q.boost) + " boost" : undefined, tone: q.state ? "good" : undefined, note: "from " + who(q.by, me), acts: live && !q.state ? [host && { label: "Answered", done: "Answered", method: "markAnswered", args: () => [q.id] }, !q.upped && { label: "I want this too", done: "Counted", method: "up", args: () => [q.id] }, !host && { label: "Boost it", done: "Boosted", method: "boost", say: "The host only gets this by answering. Otherwise it comes back to you.", fields: [{ key: "amount", label: "Amount (G$)", kind: "gd", hint: "20" }], args: (f) => [q.id, f.gd("amount")], spend: (f) => f.gd("amount") }] : [] })) },
  };
}

export const product: Product<Data> = { address, abi: MidnightQuestionsfdacAbi, icon: MessagesSquare, load, sample, view,
  layout: [["hall",["scene","picture"]],["mic",["next","extra","stats"]],["seats",["list","words","how"]]],
  how: [
  "The host opens a session and puts the link on the screen.",
  "Anyone can ask. Everyone taps the questions they want answered.",
  "Add G$ to boost a question. The host only gets it by answering.",
  "When the session ends, boosts on unanswered questions go back to whoever sent them.",
  "If the host forgets to end it, it ends by itself after a day."
] };
