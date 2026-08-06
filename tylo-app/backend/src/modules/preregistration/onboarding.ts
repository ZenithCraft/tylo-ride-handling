import { DocumentType, OnboardingStep } from '@prisma/client';

/**
 * Every document a driver must provide before the application can be
 * submitted. Lives here rather than in either service because both the
 * pre-registration and documents modules gate on it.
 */
/**
 * Every document the app shows, in the order the design lists them.
 *
 * The licence comes first and stands alone: it has its own step, before the
 * vehicle is even described, because it proves the person rather than the car.
 */
export const ALL_DOCUMENTS: DocumentType[] = [
  DocumentType.license,
  DocumentType.insurance,
  DocumentType.registration,
  DocumentType.inspection,
];

/**
 * Documents that gate submission.
 *
 * Inspection is absent deliberately. The design draws it unchecked with its
 * upload disabled while **Next** stays enabled, so it is collected when a
 * driver has it and never blocks the application — which matches reality: a
 * state inspection certificate is the one document a driver is least likely to
 * be holding months before launch, and it expires before then anyway.
 */
export const REQUIRED_DOCUMENTS: DocumentType[] = [
  DocumentType.license,
  DocumentType.insurance,
  DocumentType.registration,
];

/** Collected on the vehicle-documents step — everything except the licence. */
export const VEHICLE_DOCUMENTS: DocumentType[] = [
  DocumentType.insurance,
  DocumentType.registration,
  DocumentType.inspection,
];

/**
 * The order the design walks a driver through.
 *
 * Five entries, rendered as "Step 2 of 6" through "Step 6 of 6" — the intro
 * screen is step 1 and holds no server state. `OnboardingStep.review` is not
 * in this list: submission is now the act of finishing step 6, and what
 * followed it is the under-review screen rather than another form.
 */
export const STEP_ORDER: OnboardingStep[] = [
  OnboardingStep.personal_info,
  OnboardingStep.license,
  OnboardingStep.vehicle_info,
  OnboardingStep.documents,
  OnboardingStep.verification,
];

/** What the app shows beside the counter. Kept server-side so wording changes
 * do not need a store release. */
export const STEP_LABELS: Record<string, string> = {
  [OnboardingStep.personal_info]: 'Personal Information',
  [OnboardingStep.license]: "Driver's Licence",
  [OnboardingStep.vehicle_info]: 'Vehicle Details',
  [OnboardingStep.documents]: 'Upload Documents',
  [OnboardingStep.verification]: 'Consent & Verification',
};

/** Total screens in the flow, including the intro the server does not track. */
export const TOTAL_STEPS = STEP_ORDER.length + 1;

export interface StepState {
  completedSteps: OnboardingStep[];
  nextStep: OnboardingStep | null;
}

/**
 * Marks a step complete and moves the cursor forward, never backward.
 *
 * Two rules that are easy to get wrong and produce a broken client stepper:
 *
 *  1. Editing an earlier step must not rewind `nextStep`. A driver on step 3
 *     who fixes a surname on step 1 stays on step 3.
 *  2. Re-saving the same step must not append a duplicate to `completedSteps`.
 *
 * Pure so it can be tested without a database.
 */
export function advanceSteps(
  current: StepState,
  completed: OnboardingStep,
  next: OnboardingStep,
): StepState {
  const completedSteps = current.completedSteps.includes(completed)
    ? current.completedSteps
    : [...current.completedSteps, completed];

  const nextStep =
    current.nextStep && STEP_ORDER.indexOf(current.nextStep) > STEP_ORDER.indexOf(next)
      ? current.nextStep
      : next;

  return { completedSteps, nextStep };
}
