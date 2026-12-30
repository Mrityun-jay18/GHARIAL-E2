# How to Publish `GHARIAL-E2` to GitHub (Mrityun Jay G)

Your local Git repository is **already initialized and committed** on branch `main` at:
`c:\Users\surij\OneDrive\Desktop\5G_PBL\github_repos\GHARIAL-E2-Mrityun`

### Option A: Using GitHub Website + Git (Takes 30 Seconds)
1. Sign in to GitHub as **Mrityun Jay G**.
2. Go to [https://github.com/new](https://github.com/new).
3. Enter Repository name: **`GHARIAL-E2`**
4. Leave *"Add a README file"*, *".gitignore"*, and *"license"* **UNCHECKED**.
5. Click **Create repository**.
6. Open PowerShell inside this folder and run (replace `<YOUR_GITHUB_USERNAME>`):
```powershell
git remote add origin https://github.com/<YOUR_GITHUB_USERNAME>/GHARIAL-E2.git
git push -u origin main
```

### Option B: Using GitHub CLI (`gh`) (If Installed)
```powershell
gh auth login
gh repo create GHARIAL-E2 --public --source=. --remote=origin --push
```
