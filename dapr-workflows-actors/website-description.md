An actor is a thing and a workflow is a process. A hull sensor exists, holds its state and keeps reporting. A firmware rollout starts, runs through its steps and ends. Dapr has a building block for each, and picking the wrong one costs you.

In this 35-minute lab you'll use Dapr workflows and actors from .NET, Python, Java, or TypeScript, aboard the starship *ISV Meridian*. Hours into the Tessaly Drift, the hull sensors in section A disagree with each other, and the chief engineer puts you on it. You'll bring the sensor grid up and run a self-test as a workflow, and see what each tool keeps on the Dapr Dev Dashboard.

Next you'll interrupt a firmware rollout with a power surge, once done by actors and once as a workflow, and see which one finishes. Then you'll record a burst of 100 readings as workflows and compare what that costs with an actor that keeps only the current value. You'll repair a hull plate that has to wait for a timer and an inspection, with actor reminders and with a workflow that shows what it's waiting on. Finally, you'll connect the two: the actor notices a hot reading, and the workflow runs the repair.

You'll finish knowing what separates an actor from a workflow, when to choose each, and how to use them together.
