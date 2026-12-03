<cfscript>
    if(structKeyExists(session, "role") && session.role != "") {
        location(url=application.authSuccessRedirect, addToken=false);
    }

    mail = new components.Mail("noreply");

</cfscript>

<cfparam name="url.state" default="">

<!---
state="" -> send_recovery_code (find user, save & send code) -> state=code_sent
state=code_sent -> user_input_code (check code and expiry) -> state=allow_reset
state=allow_reset -> reset_password (update password, clear session) -> state=password_reset
--->

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="templates/sharedHTMLHead.cfm">
    </head>

    <body>
        <cfinclude template="templates/navbar.cfm">

        <cfif url.state == "send_recovery_code" && cgi.request_method == "POST" && structKeyExists(form, "email") && form.email != "">
            <cfscript>
                //check if user exists
                res = queryExecute(
                    "SELECT TOP (1) *
                    FROM [user] AS u
                    WHERE u.email = :email",
                    {
                        email: { cfsqltype: "cf_sql_varchar", value: form.email }
                    },
                    {
                        datasource: application.datasourceName
                    }
                );

                if(!res.recordCount()) {
                    errmsg = "Error, account does not exist";
                    location(url="?error=#urlEncodedFormat(errmsg)#", addToken=false);
                }

                refresh_token = randRange(10000000, 99999999).toString() // keep it simple for now, TODO make it more secure with alpha if needed

                queryExecute(
                    "INSERT INTO [password_refresh] (user_id, password_refresh_token, password_refresh_expiry)
                    VALUES (:user_id, :refresh_token, :expiry)",
                    {
                        user_id: { cfsqltype: "cf_sql_bigint", value: res.user_id[1] },
                        refresh_token: { cfsqltype: "cf_sql_nvarchar", value: refresh_token },
                        expiry: { cfsqltype: "cf_sql_timestamp", value: dateAdd("n", 15, now()) }
                    },
                    {
                        datasource: application.datasourceName
                    }
                );

                currentURL = getPageContext().getRequest().getRequestURL().toString();
                recoveryURL = currentURL & "?state=code_sent";

                mail.send(
                    subject="confirm your email", 
                    body="
                    <h2>MedManage</h2>
                    <br /><br />
                    <h3>Do not share this code with anyone</h3>
                    <h1>Token: #refresh_token#</h1>
                    <br /><br />
                    <h4><a href=#recoveryURL#>Return to webpage to enter token</a><h4>
                    ", 
                    toAddr=form.email
                );

                structDelete(session, "allow_reset_for_user_id");
                
                session.reset_test_user_id = res.user_id[1];
                location(url=recoveryURL, addToken=false);
            </cfscript>

        <cfelseif url.state == "user_input_code" && cgi.request_method == "POST" && structKeyExists(session, "reset_test_user_id") && structKeyExists(form, "code") && len(form.code)>
            <cfscript>
                test_user_id = session.reset_test_user_id;
                //keep the user id during failed attempts so they can retry
                res = queryExecute(
                    "SELECT TOP (1) *
                    FROM password_refresh AS pr
                    WHERE pr.user_id = :user_id
                    ORDER BY pr.created_at DESC",
                    {
                        user_id: { cfsqltype: "cf_sql_bigint", value: test_user_id }
                    },
                    {
                        datasource: application.datasourceName
                    }
                );

                if(!res.recordCount() || res.password_refresh_token[1] != form.code) {
                    location(url="?state=code_sent&error=#urlEncodedFormat('Code was not found, please try again')#", addToken=false);
                }

                if(now() > res.password_refresh_expiry[1]) {
                    structDelete(session, "reset_test_user_id");
                    location(url="?error=#urlEncodedFormat('Code is expired, please request another one')#", addToken=false);
                }

                //successful, reset
                session.allow_reset_for_user_id = test_user_id;
                structDelete(session, "reset_test_user_id");
                location(url="?state=allow_reset", addToken=false);
            </cfscript>

        <cfelseif url.state == "reset_password" && cgi.request_method == "POST" && structKeyExists(session, "allow_reset_for_user_id") && structKeyExists(form, "password")>
            <cfscript>
                queryExecute(
                    "UPDATE [user]
                    SET hashed_password = :hashed_password
                    WHERE user_id = :user_id",
                    {
                        hashed_password: { cfsqltype: "cf_sql_varchar", value: passwordHashGenerate(form.password) },
                        user_id: { cfsqltype: "cf_sql_bigint", value: session.allow_reset_for_user_id }
                    },
                    {
                        datasource: application.datasourceName
                    }
                );

                sessionInvalidate();
                location(url="?state=password_reset", addToken=false);
            </cfscript>

        <cfelseif url.state == "code_sent">
            <cfif !structKeyExists(session, "reset_test_user_id")>
                <cflocation url="reset_password.cfm" addtoken="false">
            </cfif>

            <div class="auth">
                <h1>Enter your code</h1>
                <p class="muted">Type the eight-character code from your email. It expires in 15 minutes.</p>
                <cfif structKeyExists(url, "error")>
                    <p class="error"><cfoutput>#encodeForHTML(url.error)#</cfoutput></p>
                </cfif>
                <form class="stack" action="?state=user_input_code" method="post">
                    <label for="code">Recovery code</label>
                    <input type="text" id="code" name="code" minlength="8" maxlength="8" required />
                    <p><input type="submit" value="Verify code" /></p>
                </form>
                <p class="auth-links"><a href="reset_password.cfm">Request another code</a></p>
                <p class="auth-links"><a href="signin.cfm">Back to sign in</a></p>
            </div>

        <cfelseif url.state == "allow_reset">
            <cfif !structKeyExists(session, "allow_reset_for_user_id")>
                <cflocation url="reset_password.cfm" addtoken="false">
            </cfif>

            <div class="auth">
                <h1>Choose a new password</h1>
                <form id="resetForm" class="stack" action="?state=reset_password" method="post"
                      data-confirm="Update your password?" data-confirm-ok="Update password">
                    <label for="password">New password</label>
                    <input type="password" id="password" name="password" minlength="12" maxlength="500" pattern="(?=.*\d)(?=.*[^\w\s]).{12,}" required autocomplete="new-password" />
                    <label for="password_confirm">Confirm new password</label>
                    <input type="password" id="password_confirm" name="password_confirm" maxlength="500" required autocomplete="new-password" />
                    <p class="field-hint">At least 12 characters, with one number and one symbol.</p>
                    <p><input type="submit" value="Reset password" /></p>
                </form>
                <p class="auth-links"><a href="signin.cfm">Back to sign in</a></p>
            </div>

            <script>
                const password = document.getElementById("password");
                const passwordConfirm = document.getElementById("password_confirm");

                function validatePasswords() {
                    passwordConfirm.setCustomValidity(
                        password.value !== passwordConfirm.value ? "Passwords do not match." : ""
                    );
                }

                password.addEventListener("input", validatePasswords);
                passwordConfirm.addEventListener("input", validatePasswords);
            </script>

        <cfelseif url.state == "password_reset">
            <div class="auth">
                <h1>Password updated</h1>
                <p class="notice">You can sign in with the new password.</p>
                <p class="auth-links"><a href="signin.cfm">Back to sign in</a></p>
            </div>

        <cfelse>
            <div class="auth">
                <h1>Reset your password</h1>
                <p class="muted">Enter the email on your account. We'll send a recovery code.</p>
                <cfif structKeyExists(url, "error")>
                    <p class="error"><cfoutput>#encodeForHTML(url.error)#</cfoutput></p>
                </cfif>
                <form class="stack" action="?state=send_recovery_code" method="post">
                    <label for="email">Email</label>
                    <input type="email" id="email" name="email" maxlength="255" required autocomplete="username" />
                    <p><input type="submit" value="Send recovery code" /></p>
                </form>
                <p class="auth-links"><a href="signin.cfm">Back to sign in</a></p>
            </div>
        </cfif>
    </body>
</html>