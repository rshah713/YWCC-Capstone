<cfscript>
    if(structKeyExists(session, "role") && session.role != "") {
        location(url=application.authSuccessRedirect, addToken=false);
    }
</cfscript>

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="templates/sharedHTMLHead.cfm">
    </head>

    <body>
        
        <cfinclude template="templates/navbar.cfm" >

        <cfif !structKeyExists(url, "state")> <!-- if not started signup flow -->
            <div class="auth auth-wide">
                <p class="muted">Step 1 of 2</p>
                <h1>Create an account</h1>
                <p>Choose how you'll use MedManage. You can add the other role later with the same email.</p>

                <div class="role-choices">
                    <a class="role-choice" href="signup.cfm?state=doctor">
                        <h3>Doctor</h3>
                        <p>Schedule visits, write prescriptions, and meet with patients.</p>
                        <span class="role-go">Continue as a doctor</span>
                    </a>
                    <a class="role-choice" href="signup.cfm?state=patient">
                        <h3>Patient</h3>
                        <p>See your appointments, prescriptions, and medication reminders.</p>
                        <span class="role-go">Continue as a patient</span>
                    </a>
                </div>

                <p class="auth-links">Already have an account? <a href="signin.cfm">Sign in</a></p>
            </div>
        <cfelse>
            <cfif url.state == "doctor">
                <cfset stepText = "Step 2 of 2">
                <cfset welcomeMessage = "Doctor account">
                <cfset roleLabel = "Doctor">
            <cfelseif url.state == "patient">
                <cfset stepText = "Step 2 of 2">
                <cfset welcomeMessage = "Patient account">
                <cfset roleLabel = "Patient">
            </cfif>

            <cfif url.state == "doctor" || url.state == "patient">
                <cfoutput>
                    <div class="auth">
                        <p class="muted">#stepText#</p>
                        <div class="auth-title-row">
                            <h1>#welcomeMessage#</h1>
                            <a href="signup.cfm" aria-label="Back to role choice"><i class="fa-solid fa-arrow-left-long"></i></a>
                        </div>

                        <p id="signupMessage" class="error" hidden></p>

                        <form id="credentialsForm" class="stack" action="/api/signup.cfm" method="post">
                            <input type="hidden" name="timeZone" />
                            <input type="hidden" name="phase" value="check" />
                            <input type="hidden" name="state" value="#url.state#" />

                            <label for="email">Email</label>
                            <input type="email" id="email" name="email" maxlength="255" required autocomplete="username" />

                            <label for="password">Password</label>
                            <input type="password" id="password" name="password" maxlength="500" required autocomplete="new-password" />

                            <label for="password_confirm">Re-enter password</label>
                            <input type="password" id="password_confirm" name="password_confirm" maxlength="500" required autocomplete="new-password" />

                            <p class="field-hint">At least 12 characters, with one number and one symbol.</p>

                            <p><input type="submit" class="primary-button" value="Continue" /></p>
                        </form>

                        <!--- starts hidden for ux, user shouldnt have to re-enter as a pre-existing user requesting new role --->
                        <form id="profileForm" class="stack" action="/api/signup.cfm" method="post" hidden
                              data-confirm="Create this #lcase(roleLabel)# account?"
                              data-confirm-ok="Create account">
                            <input type="hidden" name="timeZone" />
                            <input type="hidden" name="phase" value="create" />
                            <input type="hidden" name="state" value="#url.state#" />

                            <h2>About you</h2>
                            <label for="fname">First name</label>
                            <input type="text" id="fname" name="fname" maxlength="20" required data-summary="First name" />

                            <label for="lname">Last name</label>
                            <input type="text" id="lname" name="lname" maxlength="30" required data-summary="Last name" />

                            <label for="date_of_birth">Date of birth</label>
                            <input type="date" id="date_of_birth" name="date_of_birth" required data-summary="Date of birth" />

                            <label for="gender">Gender</label>
                            <input type="text" id="gender" name="gender" maxlength="20" required data-summary="Gender" />

                            <label for="race">Race</label>
                            <input type="text" id="race" name="race" maxlength="25" required data-summary="Race" />

                            <p><input type="submit" class="primary-button" value="Create #roleLabel# account" /></p>
                        </form>

                        <p class="auth-links">Already have an account? <a href="signin.cfm">Sign in</a></p>
                    </div>

                    <script>
                        const credentialsForm = document.getElementById("credentialsForm");
                        const profileForm = document.getElementById("profileForm");
                        document.querySelectorAll('input[name="timeZone"]').forEach(function (input) {
                            input.value = Intl.DateTimeFormat().resolvedOptions().timeZone;
                        });
                        const email = document.getElementById("email");
                        const password = document.getElementById("password");
                        const passwordConfirm = document.getElementById("password_confirm");
                        
                        //used for phase=create, stored during phase=check once backend confirms items
                        let signupEmail = "";
                        let signupPassword = "";
                        let signupPasswordConfirm = "";

                        function captureCredentials() {
                            signupEmail = email.value;
                            signupPassword = password.value;
                            signupPasswordConfirm = passwordConfirm.value;
                        }

                        function validateCredentials() {
                            const passwordRequirements = /^(?=.*\d)(?=.*[^\w\s]).{12,}$/;
                            password.setCustomValidity(
                                password.value && !passwordRequirements.test(password.value)
                                    ? "Password must be at least 12 characters and include a number and a symbol."
                                    : ""
                            );
                            passwordConfirm.setCustomValidity(
                                password.value !== passwordConfirm.value
                                    ? "Passwords do not match."
                                    : ""
                            );
                        }

                        const signupMessage = document.getElementById("signupMessage");

                        function showSignupMessage(text) {
                            signupMessage.hidden = !text;
                            signupMessage.textContent = text || "";
                        }

                        async function submitSignup(form) {
                            showSignupMessage("");
                            try {
                                const formData = new FormData(form);
                                if (form === profileForm) {
                                    formData.set("email", signupEmail);
                                    formData.set("password", signupPassword);
                                    formData.set("password_confirm", signupPasswordConfirm);
                                }
                                const response = await fetch(form.action, {
                                    method: "POST",
                                    body: formData,
                                    headers: { "Accept": "application/json" }
                                });

                                const result = await response.json();

                                if (result.needsProfile) {
                                    credentialsForm.hidden = true;
                                    profileForm.hidden = false;
                                    return;
                                }

                                if (result.redirect) { //authenticated
                                    window.location.assign(result.redirect);
                                    return;
                                }

                                showSignupMessage(result.error || "Something went wrong. Please try again.");
                            } catch (error) {
                                showSignupMessage("Something went wrong. Please try again.");
                            }
                        }

                        credentialsForm.addEventListener("input", function () {
                            captureCredentials();
                            validateCredentials();
                        });
                        credentialsForm.addEventListener("submit", function (event) {
                            event.preventDefault();
                            validateCredentials();
                            if (!credentialsForm.checkValidity()) {
                                credentialsForm.reportValidity();
                                return;
                            }
                            captureCredentials();
                            submitSignup(credentialsForm);
                        });

                        profileForm.addEventListener("submit", function (event) {
                            event.preventDefault();
                            if (!profileForm.checkValidity()) {
                                profileForm.reportValidity();
                                return;
                            }
                            submitSignup(profileForm);
                        });
                    </script>
                </cfoutput>
            <cfelse>
                <cfoutput>
                    Uh oh. You're not supposed to be here. <a href="signup.cfm">Go back</a>
                </cfoutput>
            </cfif>
        </cfif>
    </body>
</html>
