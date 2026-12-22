# API traceability matrix

Every operation of the App API traced from the screen to the call, by reading the code and not only its names. `Datasource → Repository → Cubit → UI`; issues are in [INTEGRATION_ISSUES.md](INTEGRATION_ISSUES.md).

| Status | When the audit began | Now |
|---|---|---|
| FULLY INTEGRATED | 39 | 68 |
| PARTIALLY INTEGRATED | 11 | 1 |
| OUTDATED CONTRACT | 1 | 0 |
| INCORRECTLY INTEGRATED | 9 | 0 |
| NOT INTEGRATED | 17 | 8 |
| DUPLICATED | 0 | 0 |
| DEPRECATED | 0 | 0 |
| UNVERIFIABLE | 0 | 0 |
| **Total** | **77** | **77** |

The one that stays partial is a lesson: a kids' lesson of the server's doesn't open yet (I-22), which waits for the owner. «Answered» says what the dev server was seen to do, by the fixtures of `test/fixtures/api/`, the calls of this audit and, for Google, a sign-in on the owner's phone (STATUS D-110). Of the 69 operations the app calls: 50 were seen answering, 12 only refusing (the success is read by the document), and 7 have no recorded answer.

What the statuses mean here:

- **FULLY INTEGRATED**: the path, the method, the body and the answer match the document, and a screen reaches it with its loading, error and empty states.
- **PARTIALLY INTEGRATED**: it works, and a part of its contract that the app needs isn't read or sent.
- **OUTDATED CONTRACT**: the right path with fields the server no longer (or never) has.
- **INCORRECTLY INTEGRATED**: the app has the feature, and calls a path the server doesn't have.
- **NOT INTEGRATED**: no code calls it; two of these are never the app's to call (issue I-19).

| Operation | Feature | Datasource | Repository | Cubit | Screen | Status at the start | Now | Answered | Issues |
|---|---|---|---|---|---|---|---|---|---|
| `POST /auth/register` | account | `AccountRemoteDataSource.createAccount` | AccountRepository | SignUpCubit | Sign up | FULLY INTEGRATED | FULLY INTEGRATED | Refusals only | — |
| `POST /auth/login` | account | `AccountRemoteDataSource.signIn` | AccountRepository | SignInCubit | Sign in | FULLY INTEGRATED | FULLY INTEGRATED | Refusals only | — |
| `POST /auth/google` | account | `AccountRemoteDataSource.signInWithGoogle` | AccountRepository | SignInCubit, SaveProgressCubit | Sign in, save progress | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /auth/apple` | account | — | — | — | Placeholder page | NOT INTEGRATED | NOT INTEGRATED | No record | I-17 |
| `POST /auth/guest` | account | `AccountRemoteDataSource.createGuestAccount` | AccountRepository | SaveProgressCubit | Save progress, «لاحقًا» | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /auth/trial` | account | `AccountRemoteDataSource.signInWithTrialCode` | AccountRepository | TrialCodeCubit | Trial code | FULLY INTEGRATED | FULLY INTEGRATED | Refusals only | — |
| `POST /auth/guest/upgrade/email` | account | `AccountRemoteDataSource.upgradeGuestWithEmail` | AccountRepository | SignUpCubit | Sign up, as a guest | FULLY INTEGRATED | FULLY INTEGRATED | No record | — |
| `POST /auth/guest/upgrade/google` | account | `AccountRemoteDataSource.upgradeGuestWithGoogle` | AccountRepository | SaveProgressCubit, SignInCubit | Save progress, as a guest | FULLY INTEGRATED | FULLY INTEGRATED | No record | — |
| `POST /auth/guest/upgrade/apple` | account | — | — | — | Placeholder page | NOT INTEGRATED | NOT INTEGRATED | No record | I-17 |
| `POST /auth/apple/callback` | — | — | — | — | Called by Apple, never by the app | NOT INTEGRATED | NOT INTEGRATED | No record | I-19 |
| `POST /auth/apple/notifications` | — | — | — | — | Called by Apple, never by the app | NOT INTEGRATED | NOT INTEGRATED | No record | I-19 |
| `POST /auth/refresh` | core/network | `TokenRefreshService.refresh` | AuthInterceptor | — | Every signed call | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /auth/logout` | account | `AccountRemoteDataSource.logOut` | AccountRepository | AccountCubit | «أنا»: sign out | FULLY INTEGRATED | FULLY INTEGRATED | No record | — |
| `POST /auth/email/resend` | account | `AccountRemoteDataSource.resendEmailLink` | AccountRepository | VerifyEmailCubit | Verify email sheet | FULLY INTEGRATED | FULLY INTEGRATED | No record | — |
| `POST /auth/email/verify` | account | `AccountRemoteDataSource.verifyEmail` | AccountRepository | EmailLinkCubit | The link in the email | FULLY INTEGRATED | FULLY INTEGRATED | Refusals only | — |
| `PUT /auth/email` | account | `AccountRemoteDataSource.changeEmail` | AccountRepository | VerifyEmailCubit | Verify email sheet | FULLY INTEGRATED | FULLY INTEGRATED | No record | — |
| `POST /auth/password/forgot` | account | `AccountRemoteDataSource.requestPasswordReset` | AccountRepository | ForgotPasswordCubit, CheckEmailCubit | Forgot password | FULLY INTEGRATED | FULLY INTEGRATED | No record | — |
| `POST /auth/password/reset/check` | account | `AccountRemoteDataSource.verifyPasswordLink` | AccountRepository | NewPasswordCubit | New password | PARTIALLY INTEGRATED | FULLY INTEGRATED | Refusals only | I-14 |
| `POST /auth/password/reset` | account | `AccountRemoteDataSource.resetPassword` | AccountRepository | NewPasswordCubit | New password | FULLY INTEGRATED | FULLY INTEGRATED | Refusals only | — |
| `POST /auth/password/change` | me | `ProfileRemoteDataSource.changePassword` | ProfileRepository | PreferencesCubit | Settings: password | FULLY INTEGRATED | FULLY INTEGRATED | No record | — |
| `POST /app/content-reports` | lessons | `ContentReportRemoteDataSource.send` | LessonRepository, ConceptRepository | ExerciseCubit, ConceptSessionCubit | «أبلغ عن مشكلة» | INCORRECTLY INTEGRATED | FULLY INTEGRATED | Yes | I-05 |
| `POST /app/conversations` | talk | `TalkRemoteDataSource.start` | TalkRepository | ConversationCubit | «تحدّث», a conversation lesson | INCORRECTLY INTEGRATED | FULLY INTEGRATED | Yes | I-01, I-02 |
| `GET /app/conversations/{sessionId}` | talk | `TalkRemoteDataSource.notes` | TalkRepository | ConversationCubit | The summary, when the server ended it | NOT INTEGRATED | FULLY INTEGRATED | Yes | I-01 |
| `POST /app/conversations/{sessionId}/turns` | talk | `TalkRemoteDataSource.say` | TalkRepository | ConversationCubit | The conversation | INCORRECTLY INTEGRATED | FULLY INTEGRATED | Yes | I-01 |
| `POST /app/conversations/{sessionId}/finish` | talk | `TalkRemoteDataSource.finish` | TalkRepository | ConversationCubit | The summary | INCORRECTLY INTEGRATED | FULLY INTEGRATED | Yes | I-01 |
| `PUT /app/devices/{deviceId}/push-token` | notifications | `PushTokenRemoteDataSource.register` | PushTokenRepository | PushTokenSync (service) | None: on its own once allowed | INCORRECTLY INTEGRATED | FULLY INTEGRATED | Yes | I-08 |
| `DELETE /app/devices/{deviceId}/push-token` | notifications | `PushTokenRemoteDataSource.remove` | PushTokenRepository | PushTokenSync (service) | None: when the phone stops allowing them | NOT INTEGRATED | FULLY INTEGRATED | Yes | I-08 |
| `GET /app/enrollments` | tracks | `EnrollmentsReader.all` | TrackRepository, HomeRepository, UnitRepository, PlacementRepository | HomeCubit, UnitCubit, LevelCubit | Home, unit, placement | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /app/enrollments` | tracks | `TrackRemoteDataSource.join` | TrackRepository | JoinTrackCubit | «أنا»: «انضم» | NOT INTEGRATED | FULLY INTEGRATED | Yes | I-18 |
| `PUT /app/enrollments/{trackId}/active` | me | `ProfileRemoteDataSource.switchTrack` | ProfileRepository | MeCubit | «أنا»: switch track | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `PUT /app/enrollments/{trackId}/level` | me | `ProfileRemoteDataSource.changeLevel` | ProfileRepository | MeCubit | «أنا»: change grade | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `PUT /app/enrollments/{trackId}/child` | me | — | — | — | — | NOT INTEGRATED | NOT INTEGRATED | Yes | I-16 |
| `GET /app/enrollments/{trackId}/map` | home, lessons | `HomeRemoteDataSource.getHome`, `UnitRemoteDataSource.getUnit`, `TrackRemoteDataSource.getUnits` | HomeRepository, UnitRepository, TrackRepository | HomeCubit, UnitCubit, GradeCubit | Home, unit | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/enrollments/{trackId}/conversations` | talk | `TalkRemoteDataSource.getHome` | TalkRepository | TalkCubit | «تحدّث» | INCORRECTLY INTEGRATED | FULLY INTEGRATED | Yes | I-01 |
| `POST /app/explanations` | lessons | `ExplainRemoteDataSource.explain` | ExplainRepository | ExplainCubit | «اشرح لي» | OUTDATED CONTRACT | FULLY INTEGRATED | Yes | I-07 |
| `POST /app/explanations/{explanationId}/rating` | lessons | `ExplainRemoteDataSource.rate` | ExplainRepository | ExplainCubit | «اشرح لي»: helpful or not | PARTIALLY INTEGRATED | FULLY INTEGRATED | Yes | I-07 |
| `GET /app/lessons/{lessonId}` | lessons | `LessonRemoteDataSource.getLesson`, `TalkRemoteDataSource.getScenario` | LessonRepository, TalkRepository | every lesson cubit | Every lesson, but a child's | PARTIALLY INTEGRATED | PARTIALLY INTEGRATED | Yes | I-02, I-03, I-22, I-23 |
| `GET /app/lessons/{lessonId}/resume` | lessons | `LessonRemoteDataSource.resume` | LessonRepository | every lesson cubit | Every lesson | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/lessons/{lessonId}/video` | lessons | `LessonRemoteDataSource.videoLink` | LessonRepository | GrammarLessonCubit, InteractiveVideoCubit, KidLessonCubit | Video lessons | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/preview/lessons/{externalId}` | lessons | `LessonRemoteDataSource.getPreview` | LessonPreviewRepository | LessonPreviewCubit | A lesson's preview link, for a panel account | NOT INTEGRATED | FULLY INTEGRATED | Refusals only | I-19 |
| `POST /app/level-checks/{checkId}/choose` | lessons | `UnitTestRemoteDataSource.chooseLevel` | UnitTestRepository | UnitTestCubit | Unit test result | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/me` | account, me | `ProfileRemoteDataSource.getPreferences` | ProfileRepository, AccountRepository | PreferencesCubit, VerifyEmailCubit | Settings, home | PARTIALLY INTEGRATED | FULLY INTEGRATED | Yes | I-09 |
| `PUT /app/me` | me | `ProfileRemoteDataSource.rename` | ProfileRepository | PreferencesCubit | Settings: name | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/me/profile` | me | `ProfileRemoteDataSource.getProfile` | ProfileRepository | MeCubit | «أنا» | FULLY INTEGRATED | FULLY INTEGRATED | Yes | I-10 |
| `PUT /app/me/learning` | me | `ProfileRemoteDataSource.savePreferences` | ProfileRepository | PreferencesCubit | Settings: goal, reminder, «الإشعارات» | PARTIALLY INTEGRATED | FULLY INTEGRATED | Yes | I-09 |
| `POST /app/me/onboarding` | account | `AccountRemoteDataSource.submitOnboarding` | AccountRepository | SaveProgressCubit, FinishSetupCubit | Onboarding | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /app/me/deletion` | me | `ProfileRemoteDataSource.deleteAccount` | ProfileRepository | DeleteAccountCubit | Settings: delete account | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/mistake-bank` | lessons | `ConceptRemoteDataSource.getBank` | ConceptRepository | ConceptsCubit, ConceptSessionCubit | «مفاهيم للتقوية» | PARTIALLY INTEGRATED | FULLY INTEGRATED | Yes | I-03 |
| `GET /app/placement` | placement | `PlacementRemoteDataSource.getState` | PlacementRepository | PlacementIntroCubit | Placement | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /app/placement/sessions` | placement | `PlacementRemoteDataSource.startSession` | PlacementRepository | PlacementTestCubit | Placement | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/placement/sessions/{sessionId}` | placement | `PlacementRemoteDataSource.getSession` | PlacementRepository | PlacementTestCubit | Placement | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /app/placement/sessions/{sessionId}/stages/{stage}` | placement | `PlacementRemoteDataSource.submitStage` | PlacementRepository | PlacementTestCubit | Placement | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /app/placement/sessions/{sessionId}/choose` | placement | `PlacementRemoteDataSource.choose` | PlacementRepository | PlacementResultCubit | Placement result | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/progress/summary` | home | `HomeRemoteDataSource.getHome` | HomeRepository | HomeCubit | Home | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/review/today` | home | `HomeRemoteDataSource.getHome` | HomeRepository | HomeCubit | Home, «تدرّب» badge | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/shadowing` | lessons | `LessonRemoteDataSource.shadowingBests` | LessonRepository | ShadowingCubit | Shadowing | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /app/me/sign-in-methods/google` | me | `ProfileRemoteDataSource.linkSignInMethod` | ProfileRepository | SignInMethodsCubit | «وسائل الدخول» | NOT INTEGRATED | FULLY INTEGRATED | Refusals only | — |
| `POST /app/me/sign-in-methods/apple` | me | — | — | — | — | NOT INTEGRATED | NOT INTEGRATED | No record | I-17 |
| `POST /app/me/sign-in-methods/{provider}/unlink` | me | `ProfileRemoteDataSource.unlinkSignInMethod` | ProfileRepository | SignInMethodsCubit | «وسائل الدخول» | NOT INTEGRATED | FULLY INTEGRATED | Refusals only | — |
| `POST /app/me/password` | me | `ProfileRemoteDataSource.addPassword` | ProfileRepository | SignInMethodsCubit | «وسائل الدخول», the settings | NOT INTEGRATED | FULLY INTEGRATED | Refusals only | — |
| `POST /app/speak-answers` | lessons | `LessonRemoteDataSource.speakAnswer` | LessonRepository | ExerciseCubit | A spoken answer | INCORRECTLY INTEGRATED | FULLY INTEGRATED | Yes | I-04 |
| `POST /app/speech/transcriptions` | core/speech | — | — | — | — | NOT INTEGRATED | NOT INTEGRATED | No record | I-19 |
| `GET /app/lessons/{lessonId}/student-questions` | lessons | `TeacherQuestionRemoteDataSource.list` | TeacherQuestionRepository | TeacherQuestionsCubit | Grammar lesson: «اسأل المعلّم» | INCORRECTLY INTEGRATED | FULLY INTEGRATED | Yes | I-06 |
| `POST /app/lessons/{lessonId}/student-questions` | lessons | `TeacherQuestionRemoteDataSource.ask` | TeacherQuestionRepository | TeacherQuestionsCubit | Grammar lesson: «اسأل المعلّم» | INCORRECTLY INTEGRATED | FULLY INTEGRATED | Refusals only | I-06 |
| `POST /app/student-questions/{questionId}/messages` | lessons | `TeacherQuestionRemoteDataSource.followUp` | TeacherQuestionRepository | TeacherQuestionsCubit | «تابع مع المدرس» | NOT INTEGRATED | FULLY INTEGRATED | Refusals only | I-06 |
| `POST /app/lessons/{lessonId}/student-questions/seen` | lessons | `TeacherQuestionRemoteDataSource.seen` | TeacherQuestionRepository | TeacherQuestionsCubit | Opening the questions | NOT INTEGRATED | FULLY INTEGRATED | Yes | I-06 |
| `GET /app/student-questions` | lessons | `TeacherQuestionRemoteDataSource.mine` | TeacherQuestionRepository | MyQuestionsCubit | «أسئلتي للمدرس» | NOT INTEGRATED | FULLY INTEGRATED | Yes | I-13 |
| `POST /app/sync` | lessons, talk | `LessonRemoteDataSource.sync`, `ConceptRemoteDataSource.sendReviews`, `LearningTimeRemoteDataSource.sendActivity`, `TalkRemoteDataSource.sendRuns` | LessonRepository, ConceptRepository, LearningTimeRepository, TalkRepository | every lesson cubit | Every answer | PARTIALLY INTEGRATED | FULLY INTEGRATED | Yes | I-01, I-03, I-04 |
| `GET /app/system/ping` | lessons | `UnitTestRemoteDataSource.serverTime` | UnitTestRepository | UnitTestCubit | A unit test that waits | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/system/config` | settings, lessons, placement, tracks | `SettingsRemoteDataSource.getSystemConfig`, `…` | SettingsRepository, LessonRepository | SplashCubit, GoalCubit, ChallengeCubit | Launch, onboarding, support | PARTIALLY INTEGRATED | FULLY INTEGRATED | Yes | I-07, I-11 |
| `GET /app/tracks` | tracks | `TrackRemoteDataSource.getCatalog`, `.getOnboardingTracks` | TrackRepository | AudienceCubit, MeCubit | Onboarding, «أنا» | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `GET /app/unit-tests/{unitTestId}` | lessons | `UnitTestRemoteDataSource.getTest` | UnitTestRepository | UnitTestCubit | Unit test | PARTIALLY INTEGRATED | FULLY INTEGRATED | Yes | I-03 |
| `POST /app/unit-tests/{unitTestId}/submissions` | lessons | `UnitTestRemoteDataSource.submit` | UnitTestRepository | UnitTestCubit | Unit test | PARTIALLY INTEGRATED | FULLY INTEGRATED | Yes | I-03 |
| `GET /app/word-bank` | practice | `PracticeRemoteDataSource.getBank` | PracticeRepository | PracticeCubit, ReviewCubit, MyWordsCubit, KidWordsCubit | «تدرّب», «كلماتي» | PARTIALLY INTEGRATED | FULLY INTEGRATED | Yes | I-10 |
| `POST /app/lessons/{lessonId}/words` | lessons | `LessonRemoteDataSource.sendWord` | LessonRepository | reader cubits, VocabLessonCubit | The star on a word | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `DELETE /app/word-bank/words/{wordId}` | practice | `PracticeRemoteDataSource.removeWord` | PracticeRepository | MyWordsCubit | «كلماتي»: delete | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
| `POST /app/word-bank/reviews` | practice | `PracticeRemoteDataSource.sendReviews` | PracticeRepository | ReviewCubit | Review | FULLY INTEGRATED | FULLY INTEGRATED | Yes | — |
