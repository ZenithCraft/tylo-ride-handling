import { DocumentType, OnboardingStep } from '@prisma/client';
import { advanceSteps, REQUIRED_DOCUMENTS } from './onboarding';

const { personal_info, vehicle_info, documents, review } = OnboardingStep;

describe('REQUIRED_DOCUMENTS', () => {
  // The client renders one tile per entry and the submit gate checks the same
  // list, so adding a type here changes both without further edits.
  it('is the three documents a US driver must provide', () => {
    expect(REQUIRED_DOCUMENTS).toEqual([
      DocumentType.license,
      DocumentType.insurance,
      DocumentType.registration,
    ]);
  });
});

describe('advanceSteps', () => {
  it('advances a fresh application', () => {
    expect(
      advanceSteps({ completedSteps: [], nextStep: personal_info }, personal_info, vehicle_info),
    ).toEqual({ completedSteps: [personal_info], nextStep: vehicle_info });
  });

  it('does not duplicate a step when the driver re-saves it', () => {
    const result = advanceSteps(
      { completedSteps: [personal_info], nextStep: vehicle_info },
      personal_info,
      vehicle_info,
    );
    expect(result.completedSteps).toEqual([personal_info]);
  });

  // The bug this exists to prevent: a driver on documents edits their name,
  // and the app throws them back to step 2.
  it('never rewinds the cursor when an earlier step is edited', () => {
    const result = advanceSteps(
      { completedSteps: [personal_info, vehicle_info], nextStep: documents },
      personal_info,
      vehicle_info,
    );
    expect(result.nextStep).toBe(documents);
    expect(result.completedSteps).toEqual([personal_info, vehicle_info]);
  });

  it('moves forward normally from the furthest point', () => {
    const result = advanceSteps(
      { completedSteps: [personal_info, vehicle_info], nextStep: documents },
      documents,
      review,
    );
    expect(result).toEqual({
      completedSteps: [personal_info, vehicle_info, documents],
      nextStep: review,
    });
  });

  // Uploading the last required document advances documents → review. Without
  // it the client's router targets `documents` forever and bounces the driver
  // back from the Continue button, making submission impossible.
  it('advances to review once documents are complete', () => {
    const result = advanceSteps(
      { completedSteps: [personal_info, vehicle_info], nextStep: documents },
      documents,
      review,
    );
    expect(result.nextStep).toBe(review);
    expect(result.completedSteps).toEqual([personal_info, vehicle_info, documents]);
  });

  it('re-uploading a document does not rewind past review', () => {
    const result = advanceSteps(
      { completedSteps: [personal_info, vehicle_info, documents], nextStep: review },
      documents,
      review,
    );
    expect(result.nextStep).toBe(review);
    expect(result.completedSteps).toHaveLength(3);
  });

  it('treats a null cursor as "take the proposed step"', () => {
    const result = advanceSteps(
      { completedSteps: [], nextStep: null },
      personal_info,
      vehicle_info,
    );
    expect(result.nextStep).toBe(vehicle_info);
  });
});
