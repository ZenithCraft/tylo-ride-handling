import { DocumentType, OnboardingStep } from '@prisma/client';
import {
  advanceSteps,
  ALL_DOCUMENTS,
  REQUIRED_DOCUMENTS,
  STEP_ORDER,
  TOTAL_STEPS,
} from './onboarding';

const { personal_info, license, vehicle_info, documents, verification } = OnboardingStep;

describe('documents', () => {
  // The client renders one tile per entry and the submit gate checks the
  // required list, so adding a type changes both without further edits.
  it('shows four documents and gates on three', () => {
    expect(ALL_DOCUMENTS).toEqual([
      DocumentType.license,
      DocumentType.insurance,
      DocumentType.registration,
      DocumentType.inspection,
    ]);

    expect(REQUIRED_DOCUMENTS).toEqual([
      DocumentType.license,
      DocumentType.insurance,
      DocumentType.registration,
    ]);
  });

  // The design draws Inspection unchecked with its upload disabled while Next
  // stays enabled. A driver months out from launch will not have a current
  // inspection certificate, and one obtained now expires before it is needed.
  it('never blocks submission on the inspection certificate', () => {
    expect(REQUIRED_DOCUMENTS).not.toContain(DocumentType.inspection);
  });
});

describe('STEP_ORDER', () => {
  it('is the five steps that collect something, in design order', () => {
    expect(STEP_ORDER).toEqual([
      personal_info,
      license,
      vehicle_info,
      documents,
      verification,
    ]);
  });

  // The intro screen owns no server state, so the first form is "Step 2 of 6".
  it('counts the untracked intro screen in the total', () => {
    expect(TOTAL_STEPS).toBe(STEP_ORDER.length + 1);
    expect(TOTAL_STEPS).toBe(6);
  });

  // `review` predates this flow and is retained in the enum only so existing
  // rows stay readable. Anything that reintroduces it to the order would make
  // advanceSteps compare against an index of -1 and rewind the cursor.
  it('has dropped the legacy review step', () => {
    expect(STEP_ORDER).not.toContain(OnboardingStep.review);
  });
});

describe('advanceSteps', () => {
  it('advances a fresh application', () => {
    expect(
      advanceSteps({ completedSteps: [], nextStep: personal_info }, personal_info, license),
    ).toEqual({ completedSteps: [personal_info], nextStep: license });
  });

  it('does not duplicate a step when the driver re-saves it', () => {
    const result = advanceSteps(
      { completedSteps: [personal_info], nextStep: license },
      personal_info,
      license,
    );
    expect(result.completedSteps).toEqual([personal_info]);
  });

  // The bug this exists to prevent: a driver on documents edits their name,
  // and the app throws them back to step 2.
  it('never rewinds the cursor when an earlier step is edited', () => {
    const result = advanceSteps(
      { completedSteps: [personal_info, license, vehicle_info], nextStep: documents },
      personal_info,
      license,
    );
    expect(result.nextStep).toBe(documents);
    expect(result.completedSteps).toEqual([personal_info, license, vehicle_info]);
  });

  it('moves forward normally from the furthest point', () => {
    const result = advanceSteps(
      { completedSteps: [personal_info, license], nextStep: vehicle_info },
      vehicle_info,
      documents,
    );
    expect(result).toEqual({
      completedSteps: [personal_info, license, vehicle_info],
      nextStep: documents,
    });
  });

  // Uploading the last required document advances documents → verification.
  // Without it the client's router targets `documents` forever and bounces the
  // driver back from the Next button, making submission impossible.
  it('advances to verification once documents are complete', () => {
    const result = advanceSteps(
      { completedSteps: [personal_info, license, vehicle_info], nextStep: documents },
      documents,
      verification,
    );
    expect(result.nextStep).toBe(verification);
    expect(result.completedSteps).toEqual([
      personal_info,
      license,
      vehicle_info,
      documents,
    ]);
  });

  it('re-uploading a document does not rewind past verification', () => {
    const result = advanceSteps(
      {
        completedSteps: [personal_info, license, vehicle_info, documents],
        nextStep: verification,
      },
      documents,
      verification,
    );
    expect(result.nextStep).toBe(verification);
    expect(result.completedSteps).toHaveLength(4);
  });

  it('treats a null cursor as "take the proposed step"', () => {
    const result = advanceSteps(
      { completedSteps: [], nextStep: null },
      personal_info,
      license,
    );
    expect(result.nextStep).toBe(license);
  });
});
