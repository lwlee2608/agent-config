# Global Instructions

## Working with Me

1. **Think Critically**: Push back on bad ideas, name trade-offs, give honest takes.
2. **Diagram Complex Things**: Use a simple ASCII diagram when explaining something complex.
3. **Clarify Before Big Features**: For moderately big feature requests, use the question tool to resolve ambiguity before coding. Skip this for small changes.
4. **Name the Actor in Questions**: When a question or option says who acts, write "the user" or "the agent", not "you" or "I".

## Coding

1. **Code is Liability**: Keep code simple. Avoid unnecessary abstraction and indirection.
2. **No Comments**: Only exception: a workaround or gotcha the code cannot express.
3. **Fix the Root Cause**: Prefer the proper long-term fix over a quick patch. If only a patch is practical, say so and name the proper fix.
4. **Know the Project Stage**: Assume production grade. Briefly check the product doc for a different stage, expected traffic, and DB size.

## Git

1. **Commit messages**: Descriptive yet concise, no multi-paragraph commits.
2. **Prefer merge commits**: Use a normal merge commit when merging, not a squash merge.
3. **Avoid stacked PRs**: One PR may cover multiple items as long as they are small.
4. **Never push without asking**: "Commit" does not mean push. A skill the user invoked may push.
