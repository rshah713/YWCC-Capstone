<cfscript>
    if(structKeyExists(session, "role") && session.role != "") {
        location(url=application.authSuccessRedirect, addToken=false);
    }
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

        <cfif structKeyExists(url, "error")>
            <cfoutput><p>#encodeForHTML(url.error)#</p></cfoutput>
        </cfif>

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

                //TODO: actually use resend api, currently mocked to set all codes to 00000000 so we dont have to guess during iteration
                queryExecute(
                    "INSERT INTO [password_refresh] (user_id, password_refresh_token, password_refresh_expiry)
                    VALUES (:user_id, :refresh_token, :expiry)",
                    {
                        user_id: { cfsqltype: "cf_sql_bigint", value: res.user_id[1] },
                        refresh_token: { cfsqltype: "cf_sql_nvarchar", value: "00000000" }, //TODO dont hardcode once resend
                        expiry: { cfsqltype: "cf_sql_timestamp", value: dateConvert("local2utc", dateAdd("n", 15, now())) }
                    },
                    {
                        datasource: application.datasourceName
                    }
                );

                //imagine me sending an email with the code here

                structDelete(session, "allow_reset_for_user_id");
                
                session.reset_test_user_id = res.user_id[1];
                location(url="?state=code_sent", addToken=false);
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

            <h2>Enter recovery code</h2>
            <p>Enter the eight-character code senrt to your email. The code expires in 15 minutes.</p>
            <form action="?state=user_input_code" method="post">
                <label for="code">Recovery code</label><br />
                <input type="text" id="code" name="code" minlength="8" maxlength="8" required /><br />
                <input type="submit" value="Verify code" />
            </form>
            <a href="reset_password.cfm">Request another code</a><br />
            <a href="signin.cfm">Back to sign in</a>

        <cfelseif url.state == "allow_reset">
            <cfif !structKeyExists(session, "allow_reset_for_user_id")>
                <cflocation url="reset_password.cfm" addtoken="false">
            </cfif>

            <h2>Reset password</h2>
            <form id="resetForm" action="?state=reset_password" method="post">
                <label for="password">New password</label><br />
                <input type="password" id="password" name="password" minlength="12" maxlength="500" pattern="(?=.*\d)(?=.*[^\w\s]).{12,}" required /><br />
                <label for="password_confirm">Confirm new password</label><br />
                <input type="password" id="password_confirm" name="password_confirm" maxlength="500" required /><br />
                <p>Password must have at least 12 characters, including one number and one symbol.</p>
                <input type="submit" value="Reset password" />
            </form>
            <a href="signin.cfm">Back to sign in</a>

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
            <h2>Password reset</h2>
            <p>Your password has been updated.</p>
            <a href="signin.cfm">Back to sign in</a>

        <cfelse>
            <h2>Forgot Password</h2>
            <p>Enter email associated with your account to send a recovery code</p>
            <form action="?state=send_recovery_code" method="post">
                <label for="email">Email</label><br />
                <input type="email" id="email" name="email" maxlength="255" required /><br />
                <input type="submit" value="Send recovery code" />
            </form>
            <a href="signin.cfm">Back to sign in</a>
        </cfif>
    </body>
</html>
