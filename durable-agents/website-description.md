An AI agent that calls tools is a long-running process with side effects. It books the repair, charges the card, sends the mail. When it is interrupted halfway through, the question is not whether it restarts but whether it repeats the step it already finished.

In this 30-minute self-paced track you'll run a damage-control agent against Diagrid, built with CrewAI, LangGraph or Strands, whichever you prefer. The lesson is the same in all three, and the code is not: you'll see exactly which parts of each framework become durable steps, and why they differ.

Then you'll crash the agent while its slowest tool is still running, and restart it. The run picks up from the last completed step instead of calling the model again from the beginning: the Diagrid Console draws the shape of the run as a step graph, and the app's own log tells you which step was executed twice. Finally you'll find, terminate, rerun and purge a run from the CLI, reading each result in the Console.

You'll finish knowing what durable execution gives an agent, how to read an agent run after the fact, and why a tool with a side effect has to be safe to run twice.
