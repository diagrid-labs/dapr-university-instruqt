Some state belongs to one thing: a cargo hold, a shopping cart, a device. Dapr actors give each of those things its own small object with its own state, and run its calls one at a time, so you don't write locks.

In this 30-minute lab you'll use Dapr actors from .NET, Python, Java, or TypeScript, aboard the starship *ISV Meridian*. You'll start with cargo holds: each hold ID is its own actor, Dapr activates it on its first call, and puts it away again when it sits idle. You'll watch that happen on the Dapr Dev Dashboard.

Next you'll send 100 loads to one hold at the same time, once through the actor and once without it, and see why turn-based concurrency matters and what it costs. Then a quartermaster actor moves crates between holds, calling other actors, and you'll call an actor straight from the Dapr Dev Dashboard. Finally, you'll give life support a timer and a reminder, restart the app, and see which one survives.

You'll finish knowing what a virtual actor is, when actors are the right tool, and how timers and reminders differ. Complete the track to collect the Dapr University Dapr Actors badge.
