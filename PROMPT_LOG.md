# Prompt Log: MEDI (PillBox)

MEDI is an iPhone app that reads a prescription label with the camera and rings like an alarm until each dose is taken. We built it at DU Hacksgiving on November 21–22, 2026. We then kept working on it until December 23, 2026, to get it ready for the App Store.

- **What this file is:** the prompts we sent the AI tools, in order, copied word for word from the session records. Typos are left as typed.
- **Times:** Eastern Time.
- **What happened next:** each prompt has a short note on what it led to, with the commit where there is one.
- **The AI's untouched first version:** saved in [`original-app-no-edits/`](original-app-no-edits/), an exact copy of the first commit, `b78e83d`.

## Contents

1. [AI models and tools](#1-ai-models-and-tools)
2. [Initial build prompt](#2-initial-build-prompt)
3. [Clarifications before the build](#3-clarifications-before-the-build)
4. [Development process, phase by phase](#4-development-process-phase-by-phase)
5. [Prompts about React Native and Expo](#5-prompts-about-react-native-and-expo)
6. [Who wrote what](#6-who-wrote-what)
7. [Manual interventions and why](#7-manual-interventions-and-why)

---

## 1. AI models and tools

### AI models

| Tool | Model | What we used it for |
|---|---|---|
| **Claude Code**, in the Claude desktop app | **Claude Opus 5.5** (`claude-opus-5-5`). Every reply in the Claude Code sessions, Nov 21 – Dec 6, came from this model. The replies on Dec 23 came from **Claude Opus 5.6** (`claude-opus-5-6`). | Planning and writing the app, running builds and tests, installing it on the iPhone, moving screens to and from Figma, and writing the docs, including this log. |
| **Codex** desktop app | **GPT-5.6 Sol** (`gpt-5.6-sol`), high reasoning effort | A second opinion. It reviewed the code against `SPEC.md` (Nov 22), then wrote a regression test suite from that review (Nov 23–24). Codex's built-in approval reviewer (`codex-auto-review`) checked some of its commands automatically. We sent that reviewer no prompts. |

On Nov 30 two Claude Code sessions ran at the same time: one checked Codex's tests (Phase I) while the other started the App Store work (Phase J).

### Tools the AI used inside Claude Code

Counts are tool calls across the Claude Code sessions, Nov 21 – Dec 2.

| Tool | Calls | What for |
|---|---|---|
| Shell commands | 1,691 | `xcodebuild` builds and tests, `git`, simulator control, installing on the iPhone |
| iOS Simulator tool | 833 | Opening the app, tapping through screens, taking screenshots |
| Reading and editing files | 829 | Read 370, Edit 408, Write 51 |
| Figma connector | 205 | Sending app screens to Figma (Nov 21 and Nov 30), and reading our Figma frames to build them |
| Built-in browser | 37 | Previewing the MEDI pages on the portfolio site before pushing them |
| Skills | 14 | A due-diligence planning skill, Figma skills, and a diagram skill |
| Web search | 12 | Apple's current App Store rules: review guidelines, screenshot sizes, privacy manifests, subscriptions, the Small Business Program and EU trader rules |
| Artifacts | 6 | The one-page engineering diagram for the judges |
| Computer use | 15 | Clicks in Xcode, for example to run the StoreKit tests |

### Other tools we used ourselves

- **Xcode 26 and the iOS simulators:** running the app on the iPhone, StoreKit testing.
- **Figma:** our team redesigned every screen by hand.
- **An iPhone and real pill bottles:** testing the scanner and the alarms.
- **GitHub's website:** we uploaded `SPEC.md`, `openreview.md` and our README files by hand.

## 2. Initial build prompt

**Nov 21, 12:40 PM.** The same text is in [`SPEC.md`](SPEC.md).

> I want to build an app for mobile devices with a smartwatch integration. use the DU hacksgiving repo. The app is about emdication reminders. To use the App, people can take photos or upload photos of the label on their medication bottles that contains the information about the name of the medication, the amount, and the time and frequency it should be taken. The user can upload as many medications as they need to take. the app should be bale tpo identify : name of medication, dosage, when to take time and day, expiration date. once the user uploads all theri medications the app creates a virtual pill box/calendar that lists what medicatons have to be taken for each day as well as when each medication should be taken ( i.e morning, evening, night) user should be able to put in exact times if they want to. when it is time for the meds to be taen on the day of. the app should send a big notification to the users phone and watch, the notification should appear big on the lockscreen and not go away until the user confirms that they have taken their meds by clicking on the notification or opening the app and hitting a confirm taken button. The confirm taken screen should list all the meds for that time and day, as well as the confirm button. The app should also keep track of medication expiration dates and warn users when the meds are 1 month from expiration, then again 2 weeks from expiration, then again 1 week from expiration, and the day of expiration. It should include a warning for any meds that have expired nd urge the user to upload a new bottle label to confirm that they have gotten a new dose. for each medication users must upload the original bottle label so even if they have two of the same meds they have combined, the app can know if there is a difference in expiration. There can also be an option to add a medical practitioner contact who prescribes the medication and when the meds are near expiring or are running low, the app can notify the medical practitioner. if the user is already on their phone when the notification to take their meds pops up, it should cover their current activity like a screen time reminder does, however, there should be the option to silence the notifciaton until a certain time if the user is in the mdidle of something really important, however, the user cannot remvoe the notifiaton entorly and must select a time for it to come back that is on the same day and in the same dya period (i.e. if it is a morning medicaiton they cant push the notificaton to 1pm.). The app should also recognize if certain meds require a specific number of hours apart and use that to help determine when in the day to remind the user to take them.

## 3. Clarifications before the build

Before writing any code, the agent asked three questions: which platform, how labels get read, and when the demo was due.

**Question 1: platform.** The agent compared two options:
- **iPhone + Apple Watch in Swift**, using AlarmKit for lock-screen alarms, Vision for reading labels and a real Watch app.
- **iPhone + Android with Expo (React Native).** One codebase, but the alarms, label reading and Watch app would all need native add-ons. That means it couldn't run in Expo Go, and the Watch part would still be Swift.

It also warned that on iPhone only Screen Time can cover another app. The closest a normal app can get is an alarm-style alert.

| Time | Prompt | What it led to |
|---|---|---|
| 12:42 PM | > iPhone + Android | The agent moved on to question 2, about reading labels: on the phone only, or with an AI service that sends the photo off the phone. |
| 12:46 PM | > wait lets actually do it for iphone native built in swift. and lets do option one on the phone only | Platform changed to native iPhone (Swift). Labels are read on the phone only (Apple Vision plus a rule-based parser, no AI service). |
| 12:48 PM | > this is due in 6 hours and we would like the demo to be built in the next hour or 2 so we can bring the screens into figma and manually adjust the ui. Once we have the basic screens and ui sent back to you to implement, we can keep making it work. | Deadline and workflow set: build every screen quickly, hand screenshots to Figma, then implement the team's redesign. |
| 12:52 PM | *(stopped the agent while it was presenting a plan that included an Apple Watch app)* | |
| 12:52 PM | > go ahead without the watch integration for now | The Watch app was dropped. AlarmKit alarms still show on a paired Apple Watch. |

## 4. Development process, phase by phase

| Phase | Dates | What happened | AI tool |
|---|---|---|---|
| [A](#phase-a-first-build-and-hand-off-to-figma-nov-21-130154-pm) | Nov 21 | First build, screens sent to Figma | Claude Code |
| [B](#phase-b-building-our-figma-redesign-316429-pm) | Nov 21 | Building our Figma redesign | Claude Code |
| [C](#phase-c-testing-on-a-real-iphone-431609-pm) | Nov 21 | Testing on a real iPhone | Claude Code |
| [D](#phase-d-scanner-accuracy-and-alarm-polish-629747-pm) | Nov 21 | Scanner accuracy and alarm polish | Claude Code |
| [E](#phase-e-explaining-the-app-and-a-snooze-bug-748854-pm) | Nov 21 | Explaining the stack, a snooze bug, the judges' diagram | Claude Code |
| [F](#phase-f-submission-nov-22) | Nov 22 | Hackathon submission | Claude Code |
| [G](#phase-g-readme-and-portfolio-nov-22-707747-pm) | Nov 22 | Setup steps in the README, a demo page on the portfolio site | Claude Code |
| [H](#phase-h-an-independent-review-and-tests-from-codex-nov-2230) | Nov 22–30 | Code review against the spec, regression tests | Codex |
| [I](#phase-i-checking-codexs-tests-nov-30-12371255-pm) | Nov 30 | Checking Codex's tests and making them run | Claude Code |
| [J](#phase-j-app-store-plan-safety-fixes-and-the-subscription-nov-30-1238247-pm) | Nov 30 | App Store plan, safety fixes, the MEDI name, the subscription, screens to Figma | Claude Code |
| [K](#phase-k-settings-and-profile-tabs-nov-30-611657-pm) | Nov 30 | Settings and Profile tabs, the $2.99 price | Claude Code |
| [L](#phase-l-app-store-requirements-nov-30-705732-pm) | Nov 30 | App Store requirements, privacy and support pages, payments | Claude Code |
| [M](#phase-m-deployment-readiness-and-this-log-dec-23) | Dec 2–3 | Store listing, screenshots, more tests, a flaky test, this log | Claude Code |

### Phase A: first build and hand-off to Figma (Nov 21, 1:30–1:54 PM)

| Time | Prompt | What it led to |
|---|---|---|
| 1:30 PM | > Commit and push | First working version committed: `b78e83d` "Add PillBox: medication reminder iPhone app". This is the version in `original-app-no-edits/`. |
| 1:34 PM | > send all screens to a new figma file | 18 app screenshots placed in a new Figma file as iPhone-size frames. |
| 1:38 PM | > Rebuild main screens | The agent started rebuilding the screens as editable Figma layers. We stopped it at 1:46 PM. |
| 1:46 PM | > bring screenshots to figma and we will build functional screens from that | Screenshots kept as images. Our team redesigned the screens by hand in Figma. |
| 1:54 PM | > how should i run this on my phone in expo go | Explained that Expo Go can't run a native Swift app, and gave the Xcode steps instead. See [section 5](#5-prompts-about-react-native-and-expo). |

### Phase B: building our Figma redesign (3:16–4:29 PM)

| Time | Prompt | What it led to |
|---|---|---|
| 3:16 PM | > look at the figma file pillbox app screens and the frame holding the screens called main tabs updated. update the current UI to match the main tab screens in that frame collection. | Stopped by us at 3:19 PM to narrow the scope. |
| 3:21 PM | > change the first screen to onboading home in the working demo. update the current screens to match the ones titled "first screen" and "onboarding home" in the fimga file | The welcome screen and empty Home built from Figma. The app is now branded MEDI. |
| 3:34 PM | > Yes, add Karla | Approved downloading the Karla font (Google Fonts, SIL Open Font License) to match the design. |
| 3:39 PM | > once the user reachs the onboarding home screen and clicks the add pil icon. they should be taken to the screen titled "take scan page" in figma where they can actually scan their medication and slowly rotate the bottoe,  medi app should fill in the detaisl of the medicstion from the label and each info field should turn green when it is scanned. when all info is collected, the screen should chsnge to the one  in fogma titled "confirm info page" the user has the abiltiy to edit any fo the info and if they are happy with it they click the add to pillbox button which sends them to the scren titled "screen for when medication has been added and the user is choosing what to do next ". if they click add another they are sent back tot the scan screen and if they click done they see their medication in the pillbox screen . The medication will also appear on their home screen in the tab of the day and time it should be taken at. The pillbox screens should match the ones in the Figma file called pillbox base, pillbox specific view, and if a medication is expiring soon, refer to the expiring version of pillbox base for how that should be displayed. | Built the add flow (live scan with fields turning green, confirm page, "added" page), the pill box grid and detail card, and medicines showing up on Home. |
| 3:59 PM | > Change the info screen to the updated one we made in Figma | Info tab built from the Figma "07 Info" frame. We interrupted at 4:02 PM to add the next request. |
| 4:06 PM | > make it so that the red label for pils expering soon only turns red when it is 1 week before expiratiopn | Compartments turn red only within a week of expiry. Later changed to orange and red (7:03 PM). |
| 4:16 PM | > commit and push it | `454d502` "Redesign as MEDI: welcome, Home, add flow, pill box and Info". |
| 4:17 PM | > update the three screens that changed in figma | Onboarding home and scan page rebuilt to the revised frames. The welcome screen needed no change. |
| 4:24 PM | > Yes, update both | Confirm page and pill detail card rebuilt to the newer frames. |
| 4:29 PM | > Commit and push | `0d6f853` "Match the revised Figma screens: onboarding, scan, confirm and pill detail". |

### Phase C: testing on a real iPhone (4:31–6:09 PM)

| Time | Prompt | What it led to |
|---|---|---|
| 4:31 PM | > how should i tet this oj ym iphone wit xcode | Step-by-step Xcode install instructions, plus a list of what to test that the simulator couldn't. |
| 4:32 PM | > Yes, once plugged in | The agent built and signed the app for the phone. |
| 4:35 PM | > developer mode is on | |
| 4:37 PM | > Signed in, retry | |
| 4:39 PM | > Trusted, open it | First run on the phone. |
| 4:50 PM | > 1. The scan should have given information as to the name of the patient so it should auto-update in the info tab. <br>2. The contact provider does not work because there is no way to add the provider's email or contact info. Add a field for the provider's contact info in the info tab and grey out the contact provider until contact information is given. <br>3. The scanner should be able to complete the info it needs from multiple different photos; for instance, if I have different photos of multiple angles of my bottle. <br>4. The pill images in the overview cards of the pills in the pillbox main view should be line-drawing-style outlines of what the pill actually looks like. | The patient name is read from the label, provider contact fields added (reversed at 5:34 PM), up to 10 photos of one bottle are merged, and pill line drawings come from the label's description line. |
| 5:09 PM | > Commit and push | `ee84854` "Read patient names and pill looks, merge photos, gate provider contact". |
| 5:10 PM | > update the screens now to match the ones in the frame titled color pallete | Every screen recoloured to the Figma "Color pallete" frame. |
| 5:34 PM | > all looks good, keep the info screen simple like in the Figma. for contact provider. if you click text it should pull up the text screen with a blank recipient field that you fill in and the drafted message in the text box like the Apple default. for email, it should do the same. This way, users can manually write in the recipient and don't have to add it into the app. if the user does not imput a specific time to take the pill then it should have either morning, afternoon.e vening, or night in the time field | Provider fields removed. Contact now opens Apple's text or email composer with a blank "To" field and the refill request already written. The time shows the part of the day when no exact time is set. |
| 5:42 PM | > Commit and push | `9673a0d` "Apply the Color pallete look, simplify provider contact, show parts of the day". |
| 5:43 PM | > install it on my iphone, it's plugged in | |
| 5:45 PM | > can the version on my phone go from the begining and reset all the progess? i just need to test everything we updated but for the folllowing runs i want progress aved. does that make snese | The agent explained that a reset means removing the app, and that later installs keep the data. |
| 5:46 PM | > Yes, reset it | |
| 5:46 PM | > Trusted, open it | |
| 5:48 PM | > why can t the scan recognize prscrbr and the attached name on the bottle as the fill in info for provider in the app | The parser now reads abbreviated prescriber lines (PRSCRBR, PRESCR), names in "LAST, FIRST MD" order, and NP and PA-C titles. |
| 5:58 PM | > Why is there an emergency contact option? We don't have that in Figma. also update the home screen app icon to be the one titled app icon on blush. | App icon replaced with the "App icon on blush" frame. The agent explained where the emergency contact came from. |
| 6:04 PM | > Remove it | Emergency contact removed. |
| 6:09 PM | > It's plugged in | |
| 6:09 PM | > reset the data on my phone version so i can run it frokm the top | |

### Phase D: scanner accuracy and alarm polish (6:29–7:47 PM)

| Time | Prompt | What it led to |
|---|---|---|
| 6:29 PM | > the pill bottle scan is still a little inaccurate sometimes. here are screenshots of recent attempts. how can we make the scanner as accurate as possible | We attached screenshots of real scans. The scanner now votes across camera reads (a field is accepted once two reads agree), checks names against 387 drug names, gives that list to Vision as custom words, and reads times only from the directions line. |
| 6:56 PM | > its plugged in. reset the data and run it on my phpne | |
| 6:57 PM | > Trusted it | |
| 7:03 PM | > Change the expiring soon pill indicator red box color on the pillbox to an orange until it is actually expired. Then the icon card should become red. This way people dont think that their medications are expired before they actually are. also for the pill take alarm. there is an option to slide to stop it. remove the option to stop it or make it so that slide to stop takes them immediately to the app, where they have to confirm they have taken the med, and they can't close the screen until they do. also remove the little text on each pill that says "finish the whole course" | Orange within a week, red once expired. iOS won't let an app remove "slide to stop", so sliding now opens a confirm screen that can't be closed until the dose is taken or snoozed. That screen comes back after a quit. "Finish the whole course" removed. |
| 7:13 PM | > it is plugge din, run it from the begining | |
| 7:14 PM | > Trusted it | |
| 7:20 PM | > this is great, can we change the alarm that comes on when someone is already on their phone to take up the full screen? it is too smal at the top, something like an alarm card that takes up most of the scree or an alarm notfi that goes in the center of the screen rather than jsut the top | iOS draws that banner itself, so it can't be resized. Instead, the full-screen take screen appears the moment an alarm rings while MEDI is open, and tapping the banner from another app opens it. |
| 7:31 PM | > Commit and push | `bdbc33c` "Sharpen label scanning, warn before expiry in orange, lock the alarm flow". |
| 7:32 PM | > make the new version work on my iphone. reset fromthe beginign so i can work through the whole flow | |
| 7:33 PM | > Trusted it | |
| 7:35 PM | > this is great. on ethe home screen durign onbaordign when it says to click the plus button to scan a new med. can you add a glowing green circle around the plus where they should add so people dont think they ened to click the pus button in the onboarding message | Pulsing green ring around the + tab while there are no medicines. It holds still when Reduce Motion is on. |
| 7:37 PM | > Commit and push | `529c72a` "Point new users to the + tab with a glowing ring". |
| 7:38 PM | > reset my phone so i can see the onboarding ring | |
| 7:38 PM | > Trusted it | |
| 7:39 PM | > make the sun in the explanation on the onboarding screen near the add pill button point to the addpil button at the bottom so it looks like he is holding an arrow that points to it | The sun's raised arm was redrawn holding a green arrow that points at the + tab. |
| 7:45 PM | > Commit and push | `7db80db` "Have the onboarding sun point an arrow at the + tab". |
| 7:46 PM | > reset my phone so i can see the pointing sun | |
| 7:47 PM | > Trusted it | |

### Phase E: explaining the app, and a snooze bug (7:48–8:54 PM)

| Time | Prompt | What it led to |
|---|---|---|
| 7:48 PM | > explain the engineerign stack that makes this app work | Walkthrough of the stack: SwiftUI, SwiftData, VisionKit and Vision, the rule-based parser, AlarmKit, App Intents, UserNotifications and MessageUI. |
| 7:49 PM | > make the one-page diagram for the judges | Started. We stopped it at 7:55 PM to ask about a bug. |
| 7:55 PM | > why does the alamr feature not always work when i snooze | Two causes found. A snoozed test reminder never got a new alarm. Snoozing while the alarm was still ringing could fail silently. |
| 7:55 PM | > is the github repo updated? | Sent while the agent was still working. Yes: GitHub `main` was at the latest commit, `7db80db`. |
| 7:57 PM | > so if i tap snooze and set an alarm to test the alarm, the alarm should still come up | Confirmed that it wouldn't, with the version on the phone at the time. |
| 8:03 PM | > yes fix both and put it on my phone. | Both fixed. Also fixed the Settings row being hidden under the bottom bar. Tested in the simulator: a snoozed test alarm rang again on time. Installed on the phone. |
| 8:25 PM | > commt, push, send to phone from begining | `dad7692` "Make snoozed alarms ring again; show the Settings row on Info", then a fresh install. |
| 8:26 PM | > Trusted it | |
| 8:28 PM | > make the one-page diagram for the judges | One-page engineering diagram published for the judges. |
| 8:52 PM | > reset the demo for my hppme | |
| 8:52 PM | > It's plugged in | |
| 8:53 PM | > Trusted it | |
| 8:54 PM | > Try again | App opened fresh for the demo. |

### Phase F: submission (Nov 22)

| Time | Prompt | What it led to |
|---|---|---|
| 6:41 PM | > can you commit a version called original app no edits to the repo so the grades see the raw AI output? do not change anything abou tthe final polished version | `a1e133d` added `original-app-no-edits/`, an exact copy of the first commit. The finished app is unchanged. |
| 7:01 PM | > make me a prompt log including the below Your initial build prompt to the agent<br><br>* Any follow-up prompts or clarifications during the phases<br>* Prompts where you asked AI to explain React Native or Expo concepts<br>* Notes on any manual interventions you made and why | The first version of this file. |

### Phase G: README and portfolio (Nov 22, 7:07–7:47 PM)

| Time | Prompt | What it led to |
|---|---|---|
| 7:07 PM | > Commit and push | `c33f3b6` "Add PROMPT_LOG.md: every prompt sent to the AI agent". |
| 7:16 PM | > push the demo to my portoflio eebsite as well | MEDI can't run in a browser, so the agent made a demo page for the portfolio site: a 12-step walkthrough of real app screenshots, plus the judges' diagram as a "How it works" page. Portfolio repo commit `059780d`. |
| 7:37 PM | > does the readme, that you wrote cover how ot setup the app | Only partly. It covered running in the simulator, but not the iPhone setup or the bundle ID change other teams would need, and parts were out of date. |
| 7:38 PM | > Yes, update it | New "Set it up" section: requirements, getting the code, the simulator, and the iPhone. The label examples in the README and in code comments were replaced with made-up ones, and each was checked against the real parser. |
| 7:43 PM | > Yes, then commit | `f3d0d3c` "Rewrite the README with full setup steps; use made-up label examples". |
| 7:47 PM | > so are te setup instructions in ther ead me? | Yes. The agent listed the steps and where they are in the README. |

At 7:51 and 7:53 PM we wrote our own `114 readme` on GitHub's website (`4b8e39d`, `f3c0aea`).

### Phase H: an independent review and tests from Codex (Nov 22–30)

We wanted a review from a model that hadn't written the code, so we asked Codex instead of Claude. Codex worked in its own copy of the repository.

| Date and time | Prompt | What it led to |
|---|---|---|
| Nov 22, 5:51 PM | > review my app project. it is in DU-HAcksgiving repo | A review in the chat, ranked by priority. The first finding: reminders stop after tomorrow if the app isn't reopened. |
| Nov 22, 6:09 PM | *(the review prompt below)* | A review with 35 numbered findings: 13 PASS, 14 WARN and 8 FAIL. |
| Nov 22, 6:15 PM | > add openreview\.md to the repo | Codex renamed the review from `REVIEW.md` to `openreview.md` and committed it in its own copy, but couldn't push: it had no GitHub login. |
| Nov 22, 6:20 PM | > why cant i open the file | The old `REVIEW.md` link broke when the file was renamed. We uploaded `openreview.md` to GitHub ourselves at 6:32 PM (`f302b15`). |
| Nov 23, 1:29 PM | > write a test suite for medi app based on what issues you found that were flagged as warn or fail. | A new `PillBoxTests` target with 32 tests in 5 files. Tests for bugs still in the app were marked as expected failures, so the suite passed while still showing each bug: 13 passed and 19 failed as expected. One small app change: the number of days of reminders became a named constant, `scheduledDayOffsets`, so the tests could check it. |
| Nov 24, 8:25 PM | > push | `80dc1c0` "Add regression test suite for review findings". Codex put its commit on top of the newer GitHub history and pushed it. |
| Nov 26, 2:26 PM | > mak the project bacgkfgounerd white again | Codex changed the app's shared background to plain white. Not committed. |
| Nov 30, 12:31 PM | > undo the white background | Codex put the pink-to-white background back. Nothing from these two prompts reached the repository. |
| Nov 30, 12:32 PM | > commit the test suite | Already committed and pushed as `80dc1c0`, so nothing new. |
| Nov 30, 12:34 PM | > did it go to medimate repo | Yes, on `main`. |

**The 6:09 PM review prompt**, copied exactly. The backslashes are in the record as typed. (In the table above, GitHub hides the one in `openreview\.md`.)

```text
Review the React Native/Expo code in this project against the spec in SPEC.md.\
For each acceptance criterion in the spec, verify whether the code actually implements it correctly.\
Also check for:\
\- Bugs or logic errors\
\- Missing error handling\
\- Code quality issues (unclear naming, repeated code, etc.)\
\- Best practices for React Native or other technologies\
\
Format your review as a numbered list of findings, each marked as [PASS], [FAIL], or [WARN].\
Be specific. Reference file names and line numbers.\
Do not fix anything in this session. Report only.\
Export the review as REVIEW\.md at the root of the project.
```

### Phase I: checking Codex's tests (Nov 30, 12:37–12:55 PM)

| Time | Prompt | What it led to |
|---|---|---|
| 12:37 PM | > i pushed a test suite with codex, can you review it and how it effects medimat and tell me what still fails or flags | The suite didn't change how MEDI behaves, but it crashed before running any test: the simulator signing step didn't sign the test bundle. Signed by hand, it gave 13 passes and 19 expected failures, so none of the 19 problems it tracks were fixed yet. Three tests also failed outside Eastern time. |
| 12:47 PM | > will fixing the test setups change anything about the app itself | No. Both fixes touch only the test files and the signing script. |
| 12:48 PM | > Yes, fix both | The signing script now signs the test bundle too, and test dates use the device's time zone. Same result in six time zones. |
| 12:55 PM | > Commit and push | `743a778` "Make the test suite run: sign the test bundle, use the device's time zone". |

### Phase J: App Store plan, safety fixes and the subscription (Nov 30, 12:38–2:47 PM)

| Time | Prompt | What it led to |
|---|---|---|
| 12:38 PM | > I want to take medimate and turn it into an actual working app that i can download from the apple app store. help me devise a plan to get it ready and test it so that i can send it for app store review. | The agent used its due-diligence planning skill and checked Apple's current rules with 11 web searches. It wrote `APP_STORE_PLAN.md`: six phases from joining the Apple Developer Program to submitting. It found two blockers. Our free Apple team can't upload to the App Store, and the Codex tests showed 18 open bugs. The worst: alarms were only set for today and tomorrow. |
| 12:50 PM | > yes, start fixes, I also want this to be free trial for 7 days and then be a subscription that is 1.99 a month | Fixed 13 of the review's findings. Alarms now cover today plus the next 7 days and stay under iOS's limit of 64 waiting notifications. Doses keep their clock time when the clocks change, and doses too close together are no longer dropped. Pressing Taken on an alarm sets up the next week. 39 tests passed. The subscription came later (1:30 PM). |
| 1:18 PM | > lets go with MEDI | The app is called MEDI everywhere people see it: under the icon and in the camera, photo and alarm permission prompts. Internal names, like the Xcode project, stayed PillBox. |
| 1:26 PM | > is it better to do a 7 day trial and then subscripton or a shorter trial or do a freemiu with imited medication add abaility | The agent compared the three options in a table. It recommended freemium, so free users never lose a reminder. |
| 1:30 PM | > lets do a freemium with 3 free medications always and then if they want to add more it costs 3.99 a month. | MEDI Unlimited, built on Apple's StoreKit. The subscription screen appears only when adding a 4th new medicine, and nothing locks if the subscription ends. 43 tests passed. |
| 1:45 PM | > commit and push but also open each screen in the app flow in figa | `2229e4e` "Rename to MEDI, fix reminder safety issues, add MEDI Unlimited". Then the agent started capturing every screen from the simulator. |
| 1:57 PM | *(we stopped the agent)* | |
| 2:00 PM | > Yes, continue | 21 screens placed in a new Figma file, "MEDI app flow", in five rows. It's a new file because the Figma account connected that day could only view our team's original file. |
| 2:47 PM | > which file is it in infigma | In the Drafts of our own Figma account, on the page "MEDI flow (Nov 30)". |

### Phase K: Settings and Profile tabs (Nov 30, 6:11–6:57 PM)

We looked through the screens in the Figma flow file and redesigned the tab bar from there.

| Time | Prompt | What it led to |
|---|---|---|
| 6:11 PM | > i want to move all the info on settings2/3 and 3/3 on the figma flow to a seperate tab, lets add a tab with s amll settings icon int he style of the rest of the screen icons at the bottom bar and make 5 tabs. | Settings became a fifth tab, with a gear icon drawn to match the other four. Info kept only its own cards. The Figma flow file was updated. |
| 6:28 PM | > chnge the ui to match the simple and large scale ui of the info page | Settings rebuilt with Info's large white cards and big Karla text. Reminder times now open a large time wheel. |
| 6:42 PM | > get rid of hte name at the top of settings, it is already in ijfo. also change info to profiel and add a profile icon instead of the i with a circle | Name card removed from Settings. Info renamed Profile, with a person-in-a-circle icon. |
| 6:50 PM | > Commit and push | `c6458bb` "Add Settings and Profile tabs, restyle Settings like Profile". GitHub reported the repository's new name, MediMate. |
| 6:52 PM | > make the subsscription 2.99 nstead of 3.99 | $2.99 in the StoreKit test file, its test and the docs. The app reads the price from Apple, so no app code changed. |
| 6:57 PM | > Commit and push | `bac8091` "Lower MEDI Unlimited to $2.99 a month". |

### Phase L: App Store requirements (Nov 30, 7:05–7:32 PM)

| Time | Prompt | What it led to |
|---|---|---|
| 7:05 PM | > beside regstereing for an apple dveloper membership what other steps should I do to ge the app ready for app store review | Two lists. Steps only we can do in App Store Connect: create the app, tax and banking, the Small Business Program, the subscription product. And about seven code-side requirements still missing, including a privacy policy page. |
| 7:07 PM | > Yes, start them | A privacy manifest and export setting, developer tools removed from App Store builds, a medical disclaimer, an About MEDI card, version numbers, and privacy and support pages for the portfolio site. A Release build was installed and checked. |
| 7:31 PM | > Use my iCloud email | That address became the contact on the privacy and support pages. |
| 7:31 PM | > Commit and push both | `ba2535b` "Get MEDI ready for App Store review" here, and `61ad0e5` "Add MEDI privacy policy and support pages" in the portfolio repo. The privacy link inside the app now works. |
| 7:32 PM | > how should i handle payments | Keep Apple's In-App Purchase, which MEDI already uses. A web checkout like Stripe would need accounts and a server, which goes against "nothing leaves your iPhone". Our App Store Connect steps are in `APP_STORE_PLAN.md`. |

### Phase M: deployment readiness and this log (Dec 2–3)

| Time | Prompt | What it led to |
|---|---|---|
| 8:34 PM | > beside apple devloepr account qhat else are we missing for getting it deployment ready | The code requirements were done. Left: App Store Connect setup, decisions only we can make (such as our teammates' OK to publish), testing on real iPhones and TestFlight, and the store listing. Some of it could start before the developer account. |
| 8:36 PM | > Yes, start them | An Open Settings button on the scan page when camera access is off. 5 date tests (time zones, February 29, month ends) and 2 UI tests that tap through the main path. Darker text colours for contrast. 6 captioned App Store screenshots and `APP_STORE_LISTING.md`. The date tests found one limit: after a time zone change, an alarm keeps its old time until MEDI is opened. It's planned as a 1.1 fix. 52 tests passed. |
| 9:10 PM | > Commit and push | The first push was refused: GitHub had a commit this folder didn't, our reflection file added on the website at 8:21 PM (`e9567ad`). The agent checked it touched none of the same files, put this round's commit on top, and pushed `5228431` "Add App Store listing, screenshots, UI tests and contrast fixes". |
| 9:11 PM | > expalin the problem again | Explained step by step why Git refuses a push that would delete someone else's commit, and how it was fixed. |
| 9:11 PM | > rename the readme to README.md | Not done as asked: `README.md` already holds the setup guide, and the rename would have replaced it. The agent renamed the reflection to `114 FINAL PROJECT README.md` instead, fixing the `.ME` ending. It also corrected something it had said earlier: fixing the name wouldn't put the reflection on the repository's front page. |
| 9:12 PM | > Keep it separate | `2ce883b` "Rename the final project reflection to a .md file". |
| 9:28 PM | > run the testing suite again and tell me how it fares | First run: every unit test passed except the 2 StoreKit tests, which skip outside Xcode. But the "I took it" UI test failed. The agent watched the test's screen recording and found it tapped while the screen was still sliding in, and SwiftUI ignores those taps. It made the tests wait for each screen to settle, and the suite then passed 3 runs in a row. |
| 9:52 PM | > Commit and push | `c19eca6` "Wait for screens to settle before UI tests tap". |
| 9:56 PM | > make a prompt log forthis project. it must list which AI model(s)/tools you used, document the development process from start to finish (including which parts of the code were written or substantially modified by you), and include important, non-trivial prompts verbatim rather than AI-written summaries of them. | This version of the file: the models and tools, the phases after the hackathon, and who wrote what. Writing it showed that our reflection gave Codex credit for the bug fixes, which Claude Code made. |
| 10:09 PM | > correct it | One sentence in our reflection corrected: Codex wrote the test suite, and Claude Code made the fixes. We had already renamed the file `REFLECTION` on GitHub at 10:04 PM, so the fix landed there. |
| 10:13 PM | > add a entry on my portfolio for this project | MEDI already had a note on the portfolio board from Nov 22, so the agent updated it instead of adding a second one. It retook the walkthrough screens from today's app (now 15 steps, with the Profile and Settings tabs and MEDI Unlimited), made a new thumbnail, pointed the links at MediMate, and updated the "How it works" facts. |
| Dec 3, 10:46 PM | > Commit and push both | Portfolio commit `14a4112` "Update the MEDI entry to the current app". Here, this version of the log and the reflection fix, put on top of two commits we had made on GitHub's website: the `REFLECTION` rename (`ae5b642`) and `PROJECT 3  READ ME` (`18914ef`). |
| 10:50 PM | > I GOT THE DEV ACCOUNT! | The agent asked whether the paid team showed in Xcode → Settings → Accounts yet, since Xcode signs the app with whatever team it lists there. |
| 10:52 PM | > It's there now | The paid account kept the same team ID (`376TUUJ2PM`), so only the bundle IDs changed: `com.emmagelman.PillBox` became `com.emmagelman.medi`, with `mediTests` and `mediUITests` for the tests. The log names, screenshot script, README and App Store plan were changed to match. A signed Release build worked, and the unit tests passed (44 passed, 0 failed, 4 expected failures, 2 skipped). Apple signed the build with a profile that covers any app ID, which showed that `com.emmagelman.medi` still had to be registered on Apple's developer site. |
| 11:00 PM | > Commit and push | `6518d13` "Move MEDI to the paid developer team". |

### Phase N: App Store Connect, interview prep, privacy fixes and the first TestFlight build (Dec 3–23)

| Time | Prompt | What it led to |
|---|---|---|
| Dec 3, 11:04 PM | > i dont see where to do this | The agent pointed us to Certificates, IDs & Profiles → Identifiers on Apple's developer site, where we registered the App ID `com.emmagelman.medi`. |
| 11:19 PM | > where do i findv that | We created the App Store Connect record, "MEDI: Pill Alarm & Reminder". `APP_STORE_PLAN.md` now says to check the primary language and to leave China mainland out. |
| Dec 5, 12:00 PM | > explain how the app. works. i need to be able to do a short code interview | A walkthrough of the code for a code interview: the data model, scheduling, alarms and backup notifications, confirming a dose, label scanning and the subscription. No code changed. |
| 1:10 PM | > dothe testing suite run in the ci pipeline | No. The repository has no CI. The agent offered to set up GitHub Actions on a Mac runner, and we said "Not now". |
| Dec 6, 7:00 PM | > are these in place | We pasted three privacy findings: the database without complete file protection, the patient name in UserDefaults, and no Face ID lock. None were fixed yet. The agent also warned that full encryption would break the alarm's Taken button on a locked phone, because MEDI can't open its medicines then. |
| 7:03 PM | > Yes, fix them | Everything MEDI saves is now encrypted while the phone is locked: medicines, Rx numbers, label photos, dose history and the profile. The name moved into the protected profile file. There is an optional lock under **Settings → Privacy → Lock with Face ID**. To keep the alarm's Taken button working on a locked phone, a press made while it's locked is saved with only the dose time, and the dose is recorded once the phone is unlocked. 9 new tests (`PrivacyTests`). The full suite passed: 55 passed, 4 expected failures, and the 2 StoreKit tests skipped. A run started right after it failed both UI tests: the first run's test reminder went off a minute later and covered the screen. A third run passed. |
| 7:18 PM | > how did the tests do | The unit tests had all passed: 59 ran, 0 failed. The UI tests were still running. |
| 7:23 PM | > i noticed that n ym phone when i got a notification about needing to take meds still, when i pulled it down to say confirm or taken, it closed the notfiction without opening the app. | That is by design: "I took them" in a notification records the dose without opening MEDI, like the alarm's Taken button. Checking that path turned up a bug in the change above: the button started saving the dose without waiting for the save to finish, so iOS could suspend MEDI before the dose was saved. Fixed, with a test. The unit tests passed again (60). |
| 7:27 PM | > Commit and push | `07e79ef` "Encrypt saved data while locked, protect the name, add a Face ID lock". |
| 7:29 PM | > the finance stuff got qpproved for app store developer what is the next step | Apple approved the Paid Apps Agreement, tax forms and bank account. `APP_STORE_PLAN.md` step 4 now says so. Next were the Small Business Program, the MEDI Unlimited subscription in App Store Connect, a sandbox tester, and Pricing and Availability. |
| 9:09 PM | > give me the file png for the medi app icon | The agent sent the 1024 × 1024 app icon from the asset catalog. No files changed. |
| 9:15 PM | > do i ask for subrctipion review | No. Apple reviews an app's first subscription together with the first app version, so it goes in with the build. It still needs a screenshot in its Review Information, and the agent offered to make one. |
| 9:16 PM | > Yes, make it | `design/app-store-screenshots/subscription-review.png`: the MEDI Unlimited paywall at $2.99/month, from the simulator with the demo patient and the test StoreKit file. |
| 9:26 PM | > Yes, commit and push | `0dbabff` "Add the subscription review screenshot". |
| 9:28 PM | > where is the scvrrenshot | The agent gave the file's path and sent it again. |
| 9:28 PM | > added it | We had added the screenshot to the subscription in App Store Connect. `APP_STORE_PLAN.md` step 6 now says the subscription is set up. |
| 9:46 PM | > how do i do the first step. | Steps for applying to Apple's Small Business Program. No files changed. |
| Dec 23, 9:46 PM | > givr me a progress upadte on how far we are from launch | The code for 1.0 was done, but no build had been uploaded, and testing on real iPhones and the beta hadn't started. The agent's estimate was mid to late January. |
| 10:37 PM | > Yes, upload it | The agent archived version 1.0 (1) from `0dbabff`, checked the build, and uploaded it to App Store Connect. The first upload froze before the app was sent, so the agent stopped it and tried again. The second one was accepted with no errors. |
| 11:01 PM | > Yes, commit and push | This commit, "Record the first TestFlight upload". |

## 5. Prompts about React Native and Expo

MEDI isn't a React Native or Expo app. After seeing the trade-offs, we switched to native Swift 6 minutes into the project. Three moments touched on Expo:

1. **The platform question (Nov 21, 12:41 PM).** The agent explained that an Expo (React Native) version would cover iPhone and Android with one codebase. But lock-screen alarms, on-device label reading and a Watch app would each need native modules. A build with native modules can't run in Expo Go, so it would need a custom development build. The Watch app would still have to be written in Swift. We first answered "iPhone + Android", then switched to native Swift at 12:46 PM.

2. **"how should i run this on my phone in expo go" (Nov 21, 1:54 PM).** The agent explained:
   - Expo Go only runs apps written in React Native with Expo. It can't load a native SwiftUI app.
   - Moving MEDI to Expo would mean rewriting it, and AlarmKit's lock-screen alarms don't work in Expo Go.
   - So it gave the steps to install from Xcode instead: plug in the phone, turn on Developer Mode, pick the phone as the run destination, trust the developer certificate.

3. **The Codex review prompt (Nov 22, 6:09 PM)** began "Review the React Native/Expo code in this project". We reused a review prompt written for React Native projects. Codex's first finding was a WARN saying the project has no React Native or Expo code, and it reviewed the Swift code against `SPEC.md` instead.

Other prompts where we asked the AI to explain something were about the native stack, not React Native:
- Nov 21, 4:31 PM: testing on an iPhone with Xcode.
- Nov 21, 6:29 PM: making the scanner accurate.
- Nov 21, 7:20 PM: why the unlocked-phone alarm banner can't be resized.
- Nov 21, 7:48 PM: the engineering stack.
- Nov 21, 7:55 PM: the snooze bug.
- Nov 30, 1:26 PM: trial versus freemium.
- Nov 30, 7:32 PM: handling payments.
- Dec 2, 9:11 PM: why the push was refused.

## 6. Who wrote what

**In short:** the AI wrote all of the app's code. We wrote the spec, designed the screens, made the decisions and tested on a real phone. No Swift file was edited by hand.

**How we know:** commits made through Claude Code end with a `Co-Authored-By: Claude Opus 5.5` line (5.6 from Dec 23). Codex's commit and the ones we made on GitHub's website don't have it. The Claude Code and Codex session records show which tool made each change.

| Part of the project | Written by | Commits |
|---|---|---|
| **The app** (`PillBox/`, about 7,500 lines of Swift): every screen, the label scanner and parser, scheduling, alarms and notifications, SwiftData storage, the subscription, the privacy manifest | Claude Code | Every app commit from `b78e83d` (Nov 21) to `5228431` (Dec 2) |
| One small app change in `PillBox/Services/ReminderService.swift`: the `scheduledDayOffsets` constant, `0...1` | Codex | `80dc1c0`. Claude Code changed it to `0...7` in `2229e4e`. |
| **Codex's tests**: `SchedulerTests`, `LabelParserTests`, `ReminderAndArchitectureTests`, `ExpiryAndPersistenceTests` and `TestSupport` in `PillBoxTests/` | Codex wrote them; Claude Code changed them | `80dc1c0` (32 tests). Claude Code fixed their signing and time zone setup (`743a778`), then rewrote the expected failures as normal checks once it fixed those bugs (`2229e4e`). 416 of their 554 lines are still Codex's. |
| **Claude Code's tests**: `SubscriptionTests`, `SchemaTests`, `DateEdgeTests`, `PrivacyTests`, and the UI tests in `PillBoxUITests/` | Claude Code | `2229e4e`, `ba2535b`, `5228431`, `c19eca6` |
| Build and asset scripts in `Tools/`, the app icon and pill artwork, the made-up example labels in `design/sample-labels/` | Claude Code | `b78e83d` onward |
| `README.md`, `APP_STORE_PLAN.md`, `APP_STORE_LISTING.md`, the App Store screenshots in `design/app-store-screenshots/`, and this file | Claude Code | `f3d0d3c`, `2229e4e`, `ba2535b`, `5228431`, `c33f3b6` |
| `original-app-no-edits/` | An exact copy of the AI's first commit, made by Claude Code at our request | `a1e133d` |
| `openreview.md` (the code review) | Codex wrote it; we uploaded it | `f302b15` |
| `SPEC.md` (our first prompt) | Us, on GitHub's website | `df16b60` |
| `114 readme`, `REFLECTION` (our final project reflection) and `PROJECT 3  READ ME` (our project description) | Us, on GitHub's website. Claude Code renamed the reflection once (`2ce883b`) and, at our request, corrected one sentence in it about who made the fixes. We later renamed it `REFLECTION` ourselves. | `4b8e39d`, `f3c0aea`, `e9567ad`, `ae5b642`, `18914ef` |
| Screen designs, colour palette, MEDI brand, app icon design, onboarding suns | Us, in Figma. Claude Code turned each frame into SwiftUI code. | |
| MEDI pages on the portfolio site: demo walkthrough, "How it works", privacy and support pages | Claude Code, in the portfolio repository | `059780d`, `61ad0e5` |

## 7. Manual interventions and why

No Swift code was edited by hand. Every change to the app came from Claude Code, apart from one small Codex change (see [section 6](#6-who-wrote-what)). The commits we made ourselves on GitHub's website are `SPEC.md`, `openreview.md`, and our README and reflection files. Our hands-on work was decisions, design, device setup and testing.

### During the hackathon (Nov 21–22)

- **Changed the platform to native iPhone (12:46 PM).** We had first chosen iPhone + Android. The comparison showed that the alarms, label reading and Watch app would all need native add-ons in Expo, which was too much to finish in 6 hours.
- **Kept label reading on the phone.** We chose on-device reading over an AI service. Photos of health information never leave the phone, it works offline, and there's no API key or server to manage.
- **Dropped the Apple Watch app (12:52 PM).** We stopped the agent's plan to cut scope for the deadline. Alarms still appear on a paired Watch through AlarmKit.
- **Redesigned the UI by hand in Figma.** We stopped the agent from rebuilding the screens as Figma layers (1:46 PM) because we wanted to design them ourselves from the screenshots. We made the MEDI brand, the "Main tabs UPDATED" screens, the "Color pallete" frame, the onboarding suns and the "App icon on blush" icon, then had the agent build each frame.
- **Narrowed the scope while building (3:19 PM, 4:02 PM).** We interrupted the agent to have it build only the frames we had finished, and to add the expiry-colour change mid-task.
- **Approved the Karla font download (3:34 PM).** The agent asks before downloading anything, and the design needed Karla.
- **Set up the iPhone ourselves.** iOS requires a person to do these steps, so the agent couldn't:
  - plug in the phone
  - turn on Developer Mode
  - sign in to our Apple account in Xcode
  - trust the developer profile again after every reset
- **Tested with real pill bottles.** The simulator has no camera. Scanning real labels showed misreads from glare, text from behind the bottle being picked up, and abbreviated prescriber lines. We sent screenshots (6:29 PM) so the agent could fix the scanner.
- **Caught design mismatches.** We noticed the emergency contact wasn't in our Figma and had it removed (5:58–6:04 PM).
- **Reversed our own earlier request.** We had asked for provider contact fields (4:50 PM), then decided the Info screen should stay as simple as the Figma. So contact now opens the phone's own text or email composer (5:34 PM).
- **Found the snooze bug by testing on the phone (7:55 PM).** Then we had it fixed and retested.
- **Added the specification and a code review by hand on Nov 22.** We uploaded `SPEC.md` (our initial prompt) and `openreview.md` (a review of the app against that spec) through GitHub.
- **Kept the AI's first version for grading (Nov 22).** We asked for `original-app-no-edits/`, so the raw first output can be compared with the finished app.

### After the hackathon (Nov 22 – Dec 2)

- **Used a second AI as a reviewer.** We asked Codex, not Claude, to review the app against `SPEC.md`, so the review came from a model that hadn't written the code. We then had Codex turn its WARN and FAIL findings into tests, and had Claude Code check those tests before fixing the bugs they showed.
- **Uploaded Codex's review ourselves.** Codex couldn't push to GitHub, so we uploaded `openreview.md` through the website.
- **Tried a white background, then went back (Nov 26–30).** Neither change was committed.
- **Chose the name MEDI (Nov 30, 1:18 PM)** for the App Store version.
- **Changed the business model and the price.** We first asked for a 7-day trial at $1.99 a month. Then we asked the agent to compare options, chose freemium with 3 free medicines at $3.99 a month, and later lowered it to $2.99.
- **Redesigned the tab bar from the Figma flow.** Looking at the screens in Figma, we decided Settings needed its own tab, that it should look like the Info page, and that Info should become Profile.
- **Chose the contact email** for the privacy and support pages.
- **Wrote our own README and reflection on GitHub.** When the agent pointed out that renaming the reflection to `README.md` would replace the setup guide, we chose to keep it separate. Later we renamed it `REFLECTION` and added `PROJECT 3  READ ME`, a short description of the project, both on GitHub's website.
- **Asked for the whole test suite to be rerun (Dec 2).** That caught a UI test that failed only sometimes.
- **Steps only we can do, still open on Dec 2:** joining the Apple Developer Program, App Store Connect setup, tax and banking, our teammates' OK to publish, and testing on real iPhones through TestFlight.
