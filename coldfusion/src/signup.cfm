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
            <div class="card">
                <p>Step 1 of 2: Choose your role</p>
                <h3>Sign Up</h3>
                <br />
                <div class="card-subcontainer">
                    <h4>Doctor</h4>
                    <p>Schedule appointments, prescibe medications, treat people</p>
                    <button onclick="window.location.href='signup.cfm?state=doctor'" class="primary-button">Continue as doctor</button>
                </div>

                <div class="card-subcontainer">
                    <h4>Patient</h4>
                    <p>Meet with practitioners, get prescriptions and set reminders to take them</p>
                    <button onclick="window.location.href='signup.cfm?state=patient'" class="primary-button">Continue as patient</button>
                </div>

                <p>Already have an account? <a href="signin.cfm">Sign In</a></p>
            </div>
        <cfelse>
            <cfif url.state == "doctor">
                <cfset stepText = "Step 2 of 2: Create an account as a doctor">
                <cfset welcomeMessage = "Get started as a doctor">
                <cfset roleLabel = "Doctor">
            <cfelseif url.state == "patient">
                <cfset stepText = "Step 2 of 2: Create an account as a patient">
                <cfset welcomeMessage = "Get started as a patient">
                <cfset roleLabel = "Patient">
            </cfif>

            <cfif url.state == "doctor" || url.state == "patient">
                <cfoutput>
                    <div class="card">
                        <p>#stepText#</p>
                        <div style="display: flex; align-items: center;">
                            <h3>#welcomeMessage#</h3>
                            <a href="signup.cfm"><i class="fa-solid fa-arrow-left-long"></i></a>
                        </div>
                        <br />

                        <form id="credentialsForm" action="/api/signup.cfm" method="post">
                            <input type="hidden" name="timeZone" />
                            <input type="hidden" name="phase" value="check" />
                            <input type="hidden" name="state" value="#url.state#" />
                            
                            <input type="email" id="email" name="email" maxlength="255" required placeholder="email *" /><br />
                            <input type="password" id="password" name="password" maxlength="500" required placeholder="password *" /><br />
                            <input type="password" id="password_confirm" name="password_confirm" maxlength="500" required placeholder="re-enter your password *" /><br />
                            
                            <p>Password must have at least 12 characters, including one number, and one symbol</p>
                            
                            <input type="submit" class="primary-button" value="Continue" />
                        </form>

                        <!--- starts hidden for ux, user shouldnt have to re-enter as a pre-existing user requesting new role --->
                        <form id="profileForm" action="/api/signup.cfm" method="post" hidden>
                            <input type="hidden" name="timeZone" />
                            <input type="hidden" name="phase" value="create" />
                            <input type="hidden" name="state" value="#url.state#" />
                            
                            <h4>Tell us about yourself...</h4>
                            <input type="text" id="fname" name="fname" maxlength="20" required placeholder="first name *" /><br />
                            <input type="text" id="lname" name="lname" maxlength="30" required placeholder="last name *" /><br />
                            <input type="date" id="date_of_birth" name="date_of_birth" required aria-label="date of birth" /><br />
                            <input type="text" id="gender" name="gender" maxlength="20" required placeholder="gender *" /><br />
                            <input type="text" id="race" name="race" maxlength="25" required placeholder="race *" /><br />
                            <input type="submit" class="primary-button" value="Create #roleLabel# Account" />
                        </form>

                        <p>Already have an account? <a href="signin.cfm">Sign In</a></p>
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

                        async function submitSignup(form) {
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
                                }
                            } catch (error) {
                                window.alert(`error occured: ${error}`);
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
