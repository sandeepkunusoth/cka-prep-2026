## 🧪 How to Run Each Question in Killercoda (Manual Setup)

All questions in this offer are designed to be run inside **Killercoda’s CKA environment**, exactly like the real exam.

## 🔹 Step 1: Launch the Killercoda CKA Environment

1. Go to **Killercoda**
2. Select **Playground**
3. Choose **Kubernetes**
4. Select **CKA Environment**

This gives you:

- A ready Kubernetes cluster
- `kubectl` already configured
- A terminal-only interface (exam-like)

---

## 🔹 Step 2: Open the Question Files

You will be given access to the following link containing **all practice questions**:

```
https://drive.google.com/drive/u/1/folders/1KXTclbHYA9c5hNShOtJBFa-sTFwUKgJZ
```

Each question folder contains:

- `question.md`
- `prep.sh`
- `check.sh`

Open the files in your browser.

---

## 🔹 Step 3: Create the Files Manually in Killercoda

Inside the Killercoda terminal, **you manually create each file** using `vi`.

### Example: Create `prep.sh`

```bash
vi prep.sh
```

1. Press `i` (insert mode)
2. Copy the **entire content** of `prep.sh` from the provided link
3. Paste it into the terminal
4. Press `ESC`
5. Type `:wq` and press `Enter`

---

## 🔹 Step 4: Make the Script Executable

```bash
chmod +x prep.sh
```

---

## 🔹 Step 5: Set Up the Environment

Run:

```bash
./prep.sh
```

What this does:

- Creates required Kubernetes resources
- Sets the **starting state** of the question
- Simulates how the exam environment is prepared

⚠️ **Do NOT edit `prep.sh`**
It represents the exam’s initial conditions.

---

## 🔹 Step 6: Read the Question

Create and read the question file if needed:

```bash
vi question.md
```

(or read it directly from the browser)

This file describes **exactly what you must do**, just like a real CKA exam question.

---

## 🔹 Step 7: Solve the Task Manually (This Is the Exam)

You now solve the task using **only Kubernetes commands**, for example:

- `kubectl edit`
- `kubectl apply`
- `kubectl explain`
- `kubectl logs`
- `kubectl exec`

❌ No automation
❌ No solution scripts
✅ Manual execution only

---

## 🔹 Step 8: Validate Your Solution

When you believe the task is complete:

### Create `check.sh`

```bash
vi check.sh
```

Paste the full content of `check.sh` from the link.

Then:

```bash
chmod +x check.sh
./check.sh
```

### Results

- ✅ **PASS** → your solution is correct
- ❌ **FAIL** → something is wrong (re-read the question and fix it)

The checker is intentionally **strict**, just like the real exam.

---

## 🔹 Step 9: Reset and Practice Again (Recommended)

To repeat the question:

```bash
./prep.sh
```

This resets the environment so you can:

- Re-solve the task
- Improve speed
- Build muscle memory

---

## 🧠 Important Notes (READ THIS)

- You are expected to **copy–paste carefully**
- Whitespace and full content matter
- Do NOT partially paste scripts
- Do NOT modify `prep.sh` or `check.sh`

If `check.sh` fails, assume **the exam would fail**.

---

## 🎯 Why This Workflow Matches the CKA Exam

- No IDE
- No autocomplete
- No helpers
- Manual YAML editing
- Manual validation
- Strict correctness

This is **execution training**, not theory.

---

## ✅ Final Advice

> Practice until running `prep.sh → solve → check.sh` feels automatic.

If you can consistently pass these labs under time pressure,
**you are ready for the CKA exam**.
