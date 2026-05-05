git rebase --onto HEAD~3 --exec "git commit --amend --reset-author --no-edit" HEAD~3
    ```
    *This automatically goes through your last 3 commits and forces them to use your new **furry-vibe-coder** settings.*

2.  **Force push to GitHub:**
    
```bash
    git push --force
    ```

---

### Option 3: Use an "Author Filter" (If you have many commits)
If you've been working all day and have 20+ commits, use this script to swap only the incorrect email throughout the entire history:

```bash
git filter-branch --commit-filter '
    if [ "$GIT_AUTHOR_EMAIL" = "your-normal-email@example.com" ];
    then
        GIT_AUTHOR_NAME="furry-vibe-coder";
        GIT_AUTHOR_EMAIL="furry-vibe-coder@proton.me";
        git commit-tree "$@";
    else
        git commit-tree "$@";
    fi' HEAD
    