const assert = require("node:assert/strict");
const { test } = require("node:test");
const { requireVerifiedAuth } = require("../../lib/shared/helpers.js");

const verificationVariable = "REQUIRE_EMAIL_VERIFICATION";
const unverifiedRequest = {
  auth: {
    uid: "test-user",
    token: { email_verified: false },
  },
};

function withEnvironment(values, callback) {
  const previous = process.env[verificationVariable];
  try {
    if (values[verificationVariable] === undefined) {
      delete process.env[verificationVariable];
    } else {
      process.env[verificationVariable] = values[verificationVariable];
    }
    callback();
  } finally {
    if (previous === undefined) {
      delete process.env[verificationVariable];
    } else {
      process.env[verificationVariable] = previous;
    }
  }
}

test("allows authenticated users without verified email by default", () => {
  withEnvironment({}, () => {
    assert.equal(
      requireVerifiedAuth(unverifiedRequest),
      unverifiedRequest.auth,
    );
  });
});

test("can require verified email by setting REQUIRE_EMAIL_VERIFICATION=true", () => {
  withEnvironment({ REQUIRE_EMAIL_VERIFICATION: "true" }, () => {
    assert.throws(
      () => requireVerifiedAuth(unverifiedRequest),
      { code: "permission-denied" },
    );
  });
});
