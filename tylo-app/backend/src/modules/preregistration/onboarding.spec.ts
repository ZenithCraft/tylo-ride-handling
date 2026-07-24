import { OnboardingStep } from '@prisma/client';
import { advanceSteps } from './onboarding';

const { personal_info, vehicle_info, documents, review } = OnboardingStep;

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

  it('treats a null cursor as "take the proposed step"', () => {
    const result = advanceSteps(
      { completedSteps: [], nextStep: null },
      personal_info,
      vehicle_info,
    );
    expect(result.nextStep).toBe(vehicle_info);
  });
});
