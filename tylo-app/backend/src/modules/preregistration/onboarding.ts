import { DocumentType, OnboardingStep } from '@prisma/client';

/**
 * Every document a driver must provide before the application can be
 * submitted. Lives here rather than in either service because both the
 * pre-registration and documents modules gate on it.
 */
export const REQUIRED_DOCUMENTS: DocumentType[] = [
  DocumentType.license,
  DocumentType.insurance,
  DocumentType.registration,
];

export const STEP_ORDER: OnboardingStep[] = [
  OnboardingStep.personal_info,
  OnboardingStep.vehicle_info,
  OnboardingStep.documents,
  OnboardingStep.review,
];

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
