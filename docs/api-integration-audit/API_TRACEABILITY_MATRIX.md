# API traceability matrix

Every operation of the App API traced from the screen to the call, by reading the code and not only its names. `Datasource → Repository → Cubit → UI`; issues are in [INTEGRATION_ISSUES.md](INTEGRATION_ISSUES.md).

| Status | When the audit began |
|---|---|
| FULLY INTEGRATED | 39 |
| PARTIALLY INTEGRATED | 11 |
| OUTDATED CONTRACT | 1 |
| INCORRECTLY INTEGRATED | 9 |
| NOT INTEGRATED | 17 |
| DUPLICATED | 0 |
| DEPRECATED | 0 |
| UNVERIFIABLE | 0 |
| **Total** | **77** |

What the statuses mean here:

- **FULLY INTEGRATED**: the path, the method, the body and the answer match the document, and a screen reaches it with its loading, error and empty states.
- **PARTIALLY INTEGRATED**: it works, and part of its contract isn't read or sent.
- **OUTDATED CONTRACT**: the right path with fields the server no longer (or never) has.
- **INCORRECTLY INTEGRATED**: the app has the feature, and calls a path the server doesn't have.
- **NOT INTEGRATED**: no code calls it; three of these are never the app's to call (issue I-19).

| Operation | Feature | Datasource | Repository | Cubit | Screen | Status | Issues |
|---|---|---|---|---|---|---|---|
| `POST /auth/register` | account | `AccountRemoteDataSource.createAccount` | AccountRepository | SignUpCubit | Sign up | FULLY INTEGRATED | — |
| `POST /auth/login` | account | `AccountRemoteDataSource.signIn` | AccountRepository | SignInCubit | Sign in | FULLY INTEGRATED | — |
| `POST /auth/google` | account | `AccountRemoteDataSource.signInWithGoogle` | AccountRepository | SignInCubit, SaveProgressCubit | Sign in, save progress | FULLY INTEGRATED | — |
| `POST /auth/apple` | account | — | — | — | Placeholder page | NOT INTEGRATED | I-17 |
| `POST /auth/guest` | account | `AccountRemoteDataSource.createGuestAccount` | AccountRepository | SaveProgressCubit | Save progress, «لاحقًا» | FULLY INTEGRATED | — |
| `POST /auth/trial` | account | `AccountRemoteDataSource.signInWithTrialCode` | AccountRepository | TrialCodeCubit | Trial code | FULLY INTEGRATED | — |
| `POST /auth/guest/upgrade/email` | account | `AccountRemoteDataSource.upgradeGuestWithEmail` | AccountRepository | SignUpCubit | Sign up, as a guest | FULLY INTEGRATED | — |
| `POST /auth/guest/upgrade/google` | account | `AccountRemoteDataSource.upgradeGuestWithGoogle` | AccountRepository | SaveProgressCubit, SignInCubit | Save progress, as a guest | FULLY INTEGRATED | — |
| `POST /auth/guest/upgrade/apple` | account | — | — | — | Placeholder page | NOT INTEGRATED | I-17 |
| `POST /auth/apple/callback` | — | — | — | — | Called by Apple, never by the app | NOT INTEGRATED | I-19 |
| `POST /auth/apple/notifications` | — | — | — | — | Called by Apple, never by the app | NOT INTEGRATED | I-19 |
| `POST /auth/refresh` | core/network | `TokenRefreshService.refresh` | AuthInterceptor | — | Every signed call | FULLY INTEGRATED | — |
| `POST /auth/logout` | account | `AccountRemoteDataSource.logOut` | AccountRepository | AccountCubit | «أنا»: sign out | FULLY INTEGRATED | — |
| `POST /auth/email/resend` | account | `AccountRemoteDataSource.resendEmailLink` | AccountRepository | VerifyEmailCubit | Verify email sheet | FULLY INTEGRATED | — |
| `POST /auth/email/verify` | account | `AccountRemoteDataSource.verifyEmail` | AccountRepository | EmailLinkCubit | The link in the email | FULLY INTEGRATED | — |
| `PUT /auth/email` | account | `AccountRemoteDataSource.changeEmail` | AccountRepository | VerifyEmailCubit | Verify email sheet | FULLY INTEGRATED | — |
| `POST /auth/password/forgot` | account | `AccountRemoteDataSource.requestPasswordReset` | AccountRepository | ForgotPasswordCubit, CheckEmailCubit | Forgot password | FULLY INTEGRATED | — |
| `POST /auth/password/reset/check` | account | `AccountRemoteDataSource.verifyPasswordLink` | AccountRepository | NewPasswordCubit | New password | PARTIALLY INTEGRATED | I-14 |
| `POST /auth/password/reset` | account | `AccountRemoteDataSource.resetPassword` | AccountRepository | NewPasswordCubit | New password | FULLY INTEGRATED | — |
| `POST /auth/password/change` | me | `ProfileRemoteDataSource.changePassword` | ProfileRepository | PreferencesCubit | Settings: password | FULLY INTEGRATED | — |
| `POST /app/content-reports` | lessons | `LessonRemoteDataSource.sendReport`, `ConceptRemoteDataSource.sendReport` | LessonRepository, ConceptRepository | ExerciseCubit, ConceptSessionCubit | «أبلغ عن مشكلة», hidden against the server | INCORRECTLY INTEGRATED | I-05 |
| `POST /app/conversations` | talk | `TalkRemoteDataSource.start` | TalkRepository | ConversationCubit | «تحدّث», a conversation lesson | INCORRECTLY INTEGRATED | I-01, I-02 |
| `GET /app/conversations/{sessionId}` | talk | — | — | — | — | NOT INTEGRATED | I-01 |
| `POST /app/conversations/{sessionId}/turns` | talk | `TalkRemoteDataSource.say` | TalkRepository | ConversationCubit | The conversation | INCORRECTLY INTEGRATED | I-01 |
| `POST /app/conversations/{sessionId}/finish` | talk | `TalkRemoteDataSource.end`, `.notes` | TalkRepository | ConversationCubit | The summary | INCORRECTLY INTEGRATED | I-01 |
| `PUT /app/devices/{deviceId}/push-token` | notifications | `PushTokenRemoteDataSource.register` | PushTokenRepository | PushTokenSync (service) | None: on its own once allowed | INCORRECTLY INTEGRATED | I-08 |
| `DELETE /app/devices/{deviceId}/push-token` | notifications | — | — | — | Settings: «الإشعارات» | NOT INTEGRATED | I-08 |
| `GET /app/enrollments` | tracks | `EnrollmentsReader.all` | TrackRepository, HomeRepository, UnitRepository, PlacementRepository | HomeCubit, UnitCubit, LevelCubit | Home, unit, placement | FULLY INTEGRATED | — |
| `POST /app/enrollments` | tracks | — | — | — | «أنا»: «انضم», a placeholder page | NOT INTEGRATED | I-18 |
| `PUT /app/enrollments/{trackId}/active` | me | `ProfileRemoteDataSource.switchTrack` | ProfileRepository | MeCubit | «أنا»: switch track | FULLY INTEGRATED | — |
| `PUT /app/enrollments/{trackId}/level` | me | `ProfileRemoteDataSource.changeLevel` | ProfileRepository | MeCubit | «أنا»: change grade | FULLY INTEGRATED | — |
| `PUT /app/enrollments/{trackId}/child` | me | — | — | — | — | NOT INTEGRATED | I-16 |
| `GET /app/enrollments/{trackId}/map` | home, lessons | `HomeRemoteDataSource.getHome`, `UnitRemoteDataSource.getUnit`, `TrackRemoteDataSource.getUnits` | HomeRepository, UnitRepository, TrackRepository | HomeCubit, UnitCubit, GradeCubit | Home, unit | FULLY INTEGRATED | I-20 |
| `GET /app/enrollments/{trackId}/conversations` | talk | `TalkRemoteDataSource.getHome` | TalkRepository | TalkCubit | «تحدّث» | INCORRECTLY INTEGRATED | I-01 |
| `POST /app/explanations` | lessons | `ExplainRemoteDataSource.explain` | ExplainRepository | ExplainCubit | «اشرح لي» | OUTDATED CONTRACT | I-07 |
| `POST /app/explanations/{explanationId}/rating` | lessons | `ExplainRemoteDataSource.rate` | ExplainRepository | ExplainCubit | «اشرح لي»: helpful or not | PARTIALLY INTEGRATED | I-07 |
| `GET /app/lessons/{lessonId}` | lessons | `LessonRemoteDataSource.getLesson` | LessonRepository | every lesson cubit | Every lesson | PARTIALLY INTEGRATED | I-02, I-03 |
| `GET /app/lessons/{lessonId}/resume` | lessons | `LessonRemoteDataSource.resume` | LessonRepository | every lesson cubit | Every lesson | FULLY INTEGRATED | — |
| `GET /app/lessons/{lessonId}/video` | lessons | `LessonRemoteDataSource.videoLink` | LessonRepository | GrammarLessonCubit, InteractiveVideoCubit, KidLessonCubit | Video lessons | FULLY INTEGRATED | — |
| `GET /app/preview/lessons/{externalId}` | — | — | — | — | Content authors, not learners | NOT INTEGRATED | I-19 |
| `POST /app/level-checks/{checkId}/choose` | lessons | `UnitTestRemoteDataSource.chooseLevel` | UnitTestRepository | UnitTestCubit | Unit test result | FULLY INTEGRATED | — |
| `GET /app/me` | account, me | `ProfileRemoteDataSource.getPreferences` | ProfileRepository, AccountRepository | PreferencesCubit, VerifyEmailCubit | Settings, home | PARTIALLY INTEGRATED | I-09 |
| `PUT /app/me` | me | `ProfileRemoteDataSource.rename` | ProfileRepository | PreferencesCubit | Settings: name | FULLY INTEGRATED | — |
| `GET /app/me/profile` | me | `ProfileRemoteDataSource.getProfile` | ProfileRepository | MeCubit | «أنا» | FULLY INTEGRATED | I-10 |
| `PUT /app/me/learning` | me | `ProfileRemoteDataSource.savePreferences` | ProfileRepository | PreferencesCubit | Settings: goal, reminder, «الإشعارات» | PARTIALLY INTEGRATED | I-09 |
| `POST /app/me/onboarding` | account | `AccountRemoteDataSource.submitOnboarding` | AccountRepository | SaveProgressCubit, FinishSetupCubit | Onboarding | FULLY INTEGRATED | — |
| `POST /app/me/deletion` | me | `ProfileRemoteDataSource.deleteAccount` | ProfileRepository | DeleteAccountCubit | Settings: delete account | FULLY INTEGRATED | — |
| `GET /app/mistake-bank` | lessons | `ConceptRemoteDataSource.getBank` | ConceptRepository | ConceptsCubit, ConceptSessionCubit | «مفاهيم للتقوية» | PARTIALLY INTEGRATED | I-03 |
| `GET /app/placement` | placement | `PlacementRemoteDataSource.getState` | PlacementRepository | PlacementIntroCubit | Placement | FULLY INTEGRATED | — |
| `POST /app/placement/sessions` | placement | `PlacementRemoteDataSource.startSession` | PlacementRepository | PlacementTestCubit | Placement | FULLY INTEGRATED | — |
| `GET /app/placement/sessions/{sessionId}` | placement | `PlacementRemoteDataSource.getSession` | PlacementRepository | PlacementTestCubit | Placement | FULLY INTEGRATED | — |
| `POST /app/placement/sessions/{sessionId}/stages/{stage}` | placement | `PlacementRemoteDataSource.submitStage` | PlacementRepository | PlacementTestCubit | Placement | FULLY INTEGRATED | — |
| `POST /app/placement/sessions/{sessionId}/choose` | placement | `PlacementRemoteDataSource.choose` | PlacementRepository | PlacementResultCubit | Placement result | FULLY INTEGRATED | — |
| `GET /app/progress/summary` | home | `HomeRemoteDataSource.getHome` | HomeRepository | HomeCubit | Home | FULLY INTEGRATED | — |
| `GET /app/review/today` | home | `HomeRemoteDataSource.getHome` | HomeRepository | HomeCubit | Home, «تدرّب» badge | FULLY INTEGRATED | — |
| `GET /app/shadowing` | lessons | `LessonRemoteDataSource.shadowingBests` | LessonRepository | ShadowingCubit | Shadowing | FULLY INTEGRATED | — |
| `POST /app/me/sign-in-methods/google` | me | — | — | — | — | NOT INTEGRATED | I-15 |
| `POST /app/me/sign-in-methods/apple` | me | — | — | — | — | NOT INTEGRATED | I-17 |
| `POST /app/me/sign-in-methods/{provider}/unlink` | me | — | — | — | — | NOT INTEGRATED | I-15 |
| `POST /app/me/password` | me | — | — | — | — | NOT INTEGRATED | I-15 |
| `POST /app/speak-answers` | lessons | `LessonRemoteDataSource.reviewSpoken` | LessonRepository | ExerciseCubit | A spoken answer | INCORRECTLY INTEGRATED | I-04 |
| `POST /app/speech/transcriptions` | core/speech | — | — | — | — | NOT INTEGRATED | I-19 |
| `GET /app/lessons/{lessonId}/student-questions` | lessons | `TeacherQuestionRemoteDataSource.list` | TeacherQuestionRepository | TeacherQuestionsCubit | Grammar lesson: «اسأل المعلّم» | INCORRECTLY INTEGRATED | I-06 |
| `POST /app/lessons/{lessonId}/student-questions` | lessons | `TeacherQuestionRemoteDataSource.ask` | TeacherQuestionRepository | TeacherQuestionsCubit | Grammar lesson: «اسأل المعلّم» | INCORRECTLY INTEGRATED | I-06 |
| `POST /app/student-questions/{questionId}/messages` | lessons | — | — | — | — | NOT INTEGRATED | I-06 |
| `POST /app/lessons/{lessonId}/student-questions/seen` | lessons | — | — | — | — | NOT INTEGRATED | I-06 |
| `GET /app/student-questions` | lessons | — | — | — | — | NOT INTEGRATED | I-13 |
| `POST /app/sync` | lessons | `LessonRemoteDataSource.sync`, `ConceptRemoteDataSource.sendReviews`, `LearningTimeRemoteDataSource.sendActivity` | LessonRepository, ConceptRepository, LearningTimeRepository | every lesson cubit | Every answer | PARTIALLY INTEGRATED | I-01, I-03, I-04 |
| `GET /app/system/ping` | lessons | `UnitTestRemoteDataSource.serverTime` | UnitTestRepository | UnitTestCubit | A unit test that waits | FULLY INTEGRATED | — |
| `GET /app/system/config` | settings, lessons, placement, tracks | `SettingsRemoteDataSource.getSystemConfig`, `…` | SettingsRepository, LessonRepository | SplashCubit, GoalCubit, ChallengeCubit | Launch, onboarding, support | PARTIALLY INTEGRATED | I-07, I-11 |
| `GET /app/tracks` | tracks | `TrackRemoteDataSource.getCatalog`, `.getOnboardingTracks` | TrackRepository | AudienceCubit, MeCubit | Onboarding, «أنا» | FULLY INTEGRATED | — |
| `GET /app/unit-tests/{unitTestId}` | lessons | `UnitTestRemoteDataSource.getTest` | UnitTestRepository | UnitTestCubit | Unit test | PARTIALLY INTEGRATED | I-03 |
| `POST /app/unit-tests/{unitTestId}/submissions` | lessons | `UnitTestRemoteDataSource.submit` | UnitTestRepository | UnitTestCubit | Unit test | PARTIALLY INTEGRATED | I-03 |
| `GET /app/word-bank` | practice | `PracticeRemoteDataSource.getBank` | PracticeRepository | PracticeCubit, ReviewCubit, MyWordsCubit, KidWordsCubit | «تدرّب», «كلماتي» | PARTIALLY INTEGRATED | I-10 |
| `POST /app/lessons/{lessonId}/words` | lessons | `LessonRemoteDataSource.sendWord` | LessonRepository | reader cubits, VocabLessonCubit | The star on a word | FULLY INTEGRATED | — |
| `DELETE /app/word-bank/words/{wordId}` | practice | `PracticeRemoteDataSource.removeWord` | PracticeRepository | MyWordsCubit | «كلماتي»: delete | FULLY INTEGRATED | — |
| `POST /app/word-bank/reviews` | practice | `PracticeRemoteDataSource.sendReviews` | PracticeRepository | ReviewCubit | Review | FULLY INTEGRATED | — |
