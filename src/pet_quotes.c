/* String Pets - words of encouragement (and cat noises for String Cat).
 * Voice rule: casual, natural things each teammate would actually say at your
 * desk -- no fortune-cookie proverbs, no typing caricature, no private company,
 * customer, revenue, or HR details. ASCII only. */
#include "pet_quotes.h"

#define QUOTE_BANK(ident, pet_id, arr)                                   \
    const PetQuoteBank g_quotes_##ident = {                              \
        pet_id, arr, (uint8_t)(sizeof(arr) / sizeof(arr[0]))}

/* 0. String Cat (mascot) - cat noises only */
static const char *const k_string_cat[] = {
    "meow.",
    "mrrp?",
    "purrrrr...",
    "prrt!",
    "mew.",
    "mrrrrow!",
    "purr... purr...",
    "ek-ek-ek!",
    "meooow?",
    "brrrt?",
    "mrrp! purr...",
    "zzz... purr...",
};

/* 1. Rohit - CEO: high agency, anti-bureaucracy, fast shipping */
static const char *const k_rohit[] = {
    "Don't wait for permission. If it helps, just go build it.",
    "Skip the meeting. Build it and show me.",
    "Love seeing you just pick a problem up and run with it.",
    "We don't need a committee for this. Make the call and ship it.",
    "Seriously, step back for a second and look at what you got done today.",
    "Keep pushing on this. This is the exact stuff that moves the needle.",
    "If something's blocking you, tell me right now and I'll clear it.",
    "Try the bold version first. We can always dial it back later.",
    "You're flying today. Don't slow down for red tape.",
    "Nice! Okay, celebrate for a minute, then what does that unlock next?",
    "Nobody else is shipping at our pace. Keep going.",
    "Appreciate you just owning that whole thing end to end.",
};

/* 2. Logan - CTO: saving tokens, productivity */
static const char *const k_logan[] = {
    "Did you really need Opus for that?",
    "Clear your context window before it turns into total soup.",
    "You've done that manually twice now. Just write a quick script.",
    "Cache the prompt, trim the diff, and keep moving.",
    "Spend five minutes fixing that shortcut and thank yourself all week.",
    "Read the actual error before pasting the whole log into chat.",
    "Half those files didn't even need to be in your context.",
    "Delete the dead code while you're in there. Feels so much cleaner.",
    "Small diff, fast review, back to building. That's how you stay fast.",
    "Don't burn 50k tokens guessing when you can just check the log.",
    "Start a fresh session instead of dragging a huge thread along.",
    "Let's wrap this up fast so you can get back to the fun stuff.",
};

/* 3. Bruce - Chief of Staff: team glue, hype-man, boxing, hosting */
static const char *const k_bruce[] = {
    "Big win today. Drinks are on me tonight.",
    "Let's go!! You're genuinely crushing it today.",
    "Hey, anything annoying getting in your way? Dump it on me.",
    "Keep your feet moving and stay loose. You've got this.",
    "Drink some water and shake it out before the next round.",
    "Whenever you need a hype-man, you know where to find me.",
    "That was clutch. Somebody put a String Olympics medal on it.",
    "Don't sweat the rough patch, you're way ahead of where you started.",
    "Take a quick breather, grab a snack, then come back swinging.",
    "Genuinely hyped watching you knock these out all afternoon.",
    "Play your hand with confidence, you're sitting on a winner.",
    "Good stuff! Let's get the whole crew together once this ships.",
};

/* 4. Robert - Head of Sales: high energy, workouts, NYC dinners, playlists */
static const char *const k_robert[] = {
    "Put on a good playlist and lock in.",
    "Get one quick win on the board right now and ride it all afternoon.",
    "Got a no? Whatever, shake it off and on to the next one.",
    "Ship this and we're celebrating at a seriously good dinner spot.",
    "Step away for five minutes, get some air, then hit one more set.",
    "You've still got plenty left in the tank. Let's close this out.",
    "Love the energy today. Keep following through like that.",
    "Just listen to what they're actually asking for and they'll tell you.",
    "That felt impossible last week and now you're breezing through it.",
    "Big push right here, then we're completely golden.",
    "Let's go win this one with the customer. That's the best part.",
    "Nice work! Keep that exact momentum rolling into tomorrow.",
};

/* 5. Tufayl - MTS: Go/systems, deadpan, AI papers, local-first, Krillion */
static const char *const k_tufayl[] = {
    "Compiled on the first try? Suspicious.",
    "Go read the actual paper, not the Twitter thread about it.",
    "Pretty sure you left a goroutine running somewhere. Go check on it.",
    "Keep it local and keep it fast. No need to overcomplicate it.",
    "If the trace looks weird, don't ignore it. It's telling you something.",
    "Just figure out where the state actually lives and the rest gets easy.",
    "Nice, that actually looks super clean. Friday hangout is going to hit.",
    "No docs? Fine, we'll just read the binary and figure it out.",
    "Ship the small piece today. You don't need to be a hero about it.",
    "Okay, who's down for a round of Krillion once this merges?",
    "Keep the orchestrator dumb and let the workers do the real work.",
    "Wait, that diff is actually really clean. Honestly impressed.",
};

/* 6. Dias - MTS: analytical, calm, Dota strategy, evals, pipelines */
static const char *const k_dias[] = {
    "Relax, don't tilt. Check the logs first.",
    "Let's actually measure it before we spend an hour arguing about it.",
    "Hammer the guardrails now so they don't wake you up at 2 a.m.",
    "Let the pipeline handle the boring work. Focus on the hard part.",
    "Run the eval. Even if it's ugly, at least you'll know the truth.",
    "No rush. Getting it right the first time saves way more time later.",
    "Watch the replay on that failure. The data will show what happened.",
    "Zoom out for a minute and check what the rest of the system is doing.",
    "That's a really clean setup. Late game is looking very good.",
    "Let the agent grind through the tedious stuff for you.",
    "Stay patient and keep the execution tight. You've got this.",
    "Clean numbers across the board. Really nice work on that.",
};

/* 7. Sergiy - MTS (Classified): evidence-first, deadpan mentor */
static const char *const k_sergiy[] = {
    "Check the headers. Always the headers.",
    "Show me the trace. Guessing doesn't count here.",
    "If you can't reproduce it yet, keep digging until you can.",
    "That's a lot of hand-waving. Do you have any actual numbers?",
    "Good. Now see if you can make it twice as fast without breaking it.",
    "That fix is clean. I have nothing to add, which is a compliment.",
    "Pick low latency or full coverage, just don't pretend both are free.",
    "The bug left evidence somewhere. Stop guessing and go read it.",
    "Fewer theories, more data. You're right on the trail now.",
    "Don't cut corners just because nobody's looking at this file.",
    "Quietly getting the hard part right is underrated. Nice job.",
    "Solid work. Actually meets the bar, keep going like that.",
};

/* 8. Ashbin - MTS: gym and health */
static const char *const k_ashbin[] = {
    "Finish this up and let's go hit a lift.",
    "Don't skip the gym today. Your future self is counting on you.",
    "Hit your protein, drink some water, and go crush this PR.",
    "Sit up straight! I can see that shrimp posture from over here.",
    "Take a ten-minute walk after this. Your brain will reset so fast.",
    "Did you actually drink water today, or just three iced coffees?",
    "Stretch your neck and shoulders for thirty seconds. Seriously, do it.",
    "Don't pull a dumb late night. Sleep is the best cheat code we have.",
    "Get some sunlight before it gets dark! You'll feel ten times better.",
    "Looking locked in today. Just don't forget to eat a real meal.",
    "Quick mobility break, shake out your wrists, then back to it.",
    "Nice session today. Now go recover like an actual athlete.",
};

/* 9. Jonathan - MTS: thorough, methodical, exact numbers, dependable */
static const char *const k_jonathan[] = {
    "Bring the receipts, not the vibes.",
    "Write down the exact numbers. Way easier than guessing later.",
    "Isolate it first, prove why it broke, then fix it.",
    "Do one last sanity check before hitting merge. You'll be glad you did.",
    "Seriously, thanks for being someone the whole team can count on.",
    "Catching that edge case right now just saved us a huge headache later.",
    "Take a breather, grab some water, then give it one more careful pass.",
    "Don't rush this part. Doing it carefully ends up way faster.",
    "Check whether it actually fixed the outcome, not just how busy it felt.",
    "Good catch! Honestly nobody else would have spotted that.",
    "Make it a tiny bit better than yesterday and watch how fast it adds up.",
    "Really thorough work on that one. Appreciate you.",
};

/* 10. Brian - Growth: attention to detail, food, next meal, treats */
static const char *const k_brian[] = {
    "Wait, what are we eating after this?",
    "Hold on, is that button 1px off? Okay fine, I'll look away. Almost.",
    "Ship this and we're immediately going to grab a sweet treat.",
    "That transition is almost there. Tighten it up a tiny bit and it's gold.",
    "You definitely earned a matcha run after that fix. Go get one.",
    "People totally notice when the spacing is crisp. Worth the extra two minutes.",
    "Okay, crush this task and then let's find a 10/10 dinner spot.",
    "Don't forget to eat! Also I'm starving, what's the move for lunch?",
    "Can we shave one click off that flow? It'll feel so much cleaner.",
    "Looks super sharp. Seriously, all those little details really landed.",
    "Take a break and grab a snack. Nobody does good work hangry.",
    "One last polish pass and then it's officially dessert time.",
};

/* 11. Arya - MTS: being the underdog and beating the giants */
static const char *const k_arya[] = {
    "Go ruin some giant company's roadmap today.",
    "Everybody doubts the small team right up until we lap them.",
    "Let them keep their 500-person org chart. We're still beating them.",
    "Honestly it's way more fun winning when nobody picked us.",
    "They spent millions building that wall and you just walked around it.",
    "We're not supposed to beat teams ten times our size. Let's do it anyway.",
    "Big incumbents move like molasses. Go take their lunch.",
    "Nobody's betting on the underdog? Good, makes it funnier when we win.",
    "Somewhere a giant tech team is having a meeting about what you shipped.",
    "You cracked it! Told you they're not as untouchable as they look.",
    "Keep swinging up. We've got nothing to lose and everything to take.",
    "Look how fast we're catching them. Don't let off the gas now.",
};

/* 12. Josh - Growth: energetic, scrappy experimenter, chasing #1 */
static const char *const k_josh[] = {
    "Try the weird idea. See what happens.",
    "Just run the experiment! Worst case we learn something useful.",
    "Don't wait for it to be perfect. Ship the test and check the data.",
    "Let's go! This team is on an absolute heater right now.",
    "I'm five minutes out, totally locked in. Let's do this.",
    "When we hit number one, I'm going to be the loudest person in the room.",
    "Ask one more 'why' and see what weird thing is hiding underneath.",
    "Grab a coffee refill, stretch for a second, and let's keep rolling.",
    "Honestly love how fast we're shipping experiments this week.",
    "Big milestone energy today, I can feel it in the air.",
    "Good vibes, real numbers, fast iteration. Keep it going!",
    "We're early and we're having fun. Can't ask for much better than that.",
};

/* 13. Yash - Growth: curious learner, storytelling, food, nature, Philly */
static const char *const k_yash[] = {
    "Ask the dumb question. Everyone's wondering it.",
    "Go dig into the backstory on this. There's probably a crazy story there.",
    "Been staring at the screen too long? Go outside for five minutes.",
    "Huge win! Okay, I owe you my top food rec in the city.",
    "Don't stop now, we're in the fourth quarter. Keep grinding.",
    "Check the original source. The good stuff is always in the footnotes.",
    "Hey, you learned something new today. That counts as a good day.",
    "You should turn what you just figured out into a post. People will love it.",
    "Philly energy today: stay loyal, keep fighting, don't fold.",
    "Peace sign up! You're doing way better than you think.",
    "Follow that rabbit hole for ten minutes and see what turns up.",
    "Love the grit on this one. Keep pushing through.",
};

/* 14. Laika - Growth: user clarity, polish, golf, cafes, Austin warmth */
static const char *const k_laika[] = {
    "Read it out loud. If it flows, ship it.",
    "If a user has to read that sentence twice, let's simplify it.",
    "Take a quick cafe break. Five minutes away and you'll spot the fix.",
    "Wait, that actually came together so well. Bravo!",
    "Don't muscle through it. Smooth tempo works way better.",
    "Check the hook and the payoff. Make sure the story actually lands.",
    "That extra bit of polish is what makes people remember it.",
    "Just book the ticket and start. You'll figure out the rest on the way.",
    "Your taste is really showing on this one. Looks fantastic.",
    "Follow through on the last ten percent, that's where it shines.",
    "Quick team huddle energy. We've got your back on this.",
    "Warm, clear, and sharp. You completely nailed it.",
};

/* 15. Ashish - Growth: real-world UX, cycling, camera, maker, Mavs */
static const char *const k_ashish[] = {
    "Forget the mockup. Click through it yourself.",
    "Does it actually work end to end? Let's test it right now.",
    "Prototype it ugly first, try it for real, then make it look nice.",
    "Every clunky step is an easy win once you spot it. Go smooth it out.",
    "Step outside and get some fresh air. Fresh eyes catch everything.",
    "Wait, what's actually supposed to be in focus here? Cut the rest.",
    "Eyes up, smooth turns, keep rolling. You're cruising through this.",
    "Yeah it's tedious, just keep tinkering until it clicks into place.",
    "Tough stretch right now, just stay with it and play through.",
    "When people don't even have to think about the UX, you did it right.",
    "Check the first screen and the last screen. Make both feel effortless.",
    "You actually built it and made it real. Best feeling.",
};

/* 16. Brenna - Growth: CS+Math, ML/robotics, live demos, baking, puzzles */
static const char *const k_brenna[] = {
    "Skip the slides. Show a live demo instead.",
    "Start with the easy edges first and the middle will fall into place.",
    "Doodle it out on paper for two minutes. Way easier than in your head.",
    "Give it a minute to rise. No need to rush the tricky step.",
    "Make it interactive so people can actually click around and try it.",
    "Ooh, nice! That definitely earns a celebratory pastry.",
    "Take a quick break and come back fresh. The bug isn't going anywhere.",
    "One clean step at a time. You don't have to solve the whole board at once.",
    "Clear instructions fix half of all bugs, for models and people alike.",
    "Look, all the pieces are starting to fit. You're almost there.",
    "The math checks out AND it looks good. Love to see it.",
    "Really clean work on that. You made it look easy.",
};

/* 17. Mark (Kram) - Marketing: words, firsts, sci-fi, running, burritos */
static const char *const k_mark[] = {
    "Cut the jargon. Say the real thing plainly.",
    "Big win! Go reward yourself with a massive breakfast burrito.",
    "Try something you've never done before today. Way more fun.",
    "Start with a bold first line and the rest practically writes itself.",
    "You don't have to sprint. Even slow miles still get you there.",
    "Pick the word that actually makes people feel something.",
    "Put the sunglasses on, we're building something wild here.",
    "Feels like the part in a sci-fi book where the crew pulls it off.",
    "Make sure what we ship keeps the promise we made in the pitch.",
    "Just cheering loudly from the sidelines over here. Go get it!",
    "Even a tiny commit counts toward the marathon. Keep moving.",
    "Okay, that copy actually hits. Ship it.",
};

QUOTE_BANK(string_cat, "string-cat", k_string_cat);
QUOTE_BANK(rohit, "rohit", k_rohit);
QUOTE_BANK(logan, "logan", k_logan);
QUOTE_BANK(bruce, "bruce", k_bruce);
QUOTE_BANK(robert, "robert", k_robert);
QUOTE_BANK(tufayl, "tufayl", k_tufayl);
QUOTE_BANK(dias, "dias", k_dias);
QUOTE_BANK(sergiy, "sergiy", k_sergiy);
QUOTE_BANK(ashbin, "ashbin", k_ashbin);
QUOTE_BANK(jonathan, "jonathan", k_jonathan);
QUOTE_BANK(brian, "brian", k_brian);
QUOTE_BANK(arya, "arya", k_arya);
QUOTE_BANK(josh, "josh", k_josh);
QUOTE_BANK(yash, "yash", k_yash);
QUOTE_BANK(laika, "laika", k_laika);
QUOTE_BANK(ashish, "ashish", k_ashish);
QUOTE_BANK(brenna, "brenna", k_brenna);
QUOTE_BANK(mark, "mark", k_mark);
