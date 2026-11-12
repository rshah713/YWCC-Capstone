<cfscript>
    if(structKeyExists(session, "role") && session.role != "") {
        location(url=application.authSuccessRedirect, addToken=false);
    }

    if(cgi.request_method == "POST") {
        if(structKeyExists(form, "email") && structKeyExists(form, "password")) {
            res = queryExecute(
                "SELECT TOP (1) *
                FROM [user] as u
                WHERE u.email = :email",
                {
                    email: {
                        value: form.email,
                        cfsqltype = "cf_sql_varchar"
                    }
                },
                {
                    datasource: application.datasourceName
                }
            );

            if(res.recordCount() == 0 || //dne or pw is incorrect
                (structKeyExists(res, "hashed_password") && !passwordHashVerify(form.password, res.hashed_password))
            ) {
                location(url="?state=invalid", addToken=false);
            } else {
                structClear(session); //clear values from the previous login or reset flow
                session.timeZone = form.timeZone;
                session.user_id = res.user_id; //set user_id BUT NOT ROLE, role is the only SOT for authentication
                
                roles = ["doctor", "patient"];
                roles_assigned = [];
                
                //test for both roles
                for(role in roles) {                    
                    role_res = queryExecute(
                        "SELECT TOP(1) *
                        FROM [#role#] as r
                        WHERE r.user_id = :user_id",
                        {
                            user_id: { cfsqltype = "cf_sql_bigint", value = res.user_id }
                        },
                        {
                            datasource: application.datasourceName
                        }
                    );

                    if (role_res.recordCount()) {
                        arrayAppend(roles_assigned, role);
                    }

                }

                if(arrayLen(roles_assigned) == 2) {
                    session.user_id = res.user_id;
                    session.role_choice_permitted = true; //checked in signin_choice to prevent abus
                    location(url="signin_choice.cfm", addToken=false);
                } else if(arrayContains(roles_assigned, "doctor")) {
                    session.user_id = res.user_id;
                    session.role = "doctor";
                } else if(arrayContains(roles_assigned, "patient")) {
                    session.user_id = res.user_id;
                    session.role = "patient";
                } else {
                    location(url="?state=invalid", addToken=false); //should never happen where an account is made wto a role, but just in case
                }
                //anything here is logged in, with one role, and is not invalid
                location(url=application.authSuccessRedirect, addToken=false);
            }
        }
    }
</cfscript>

<!DOCTYPE HTML>
<html>
    <head>
        <cfinclude template="templates/sharedHTMLHead.cfm">
    </head>

    <body>
        <cfinclude template="templates/navbar.cfm" >

        <h1>Sign in</h1>
        
        <form action="signin.cfm" method="POST">
            <input type="hidden" name="timeZone" id="timeZone">
            <label for="email">Email*</label><br>
            <input name="email" id="email" type="email" required /><br>

            <label for="password">Password*</label><br>
            <input name="password" id="password" type="password" required /><br>
            
            <input type="submit" value="Sign in" /><br />

            <a href="reset_password.cfm">Forgot Password</a><br />
            <p>Don't have an account? <a href="signup.cfm">Sign up</a></p>
            
            <cfif structKeyExists(url, "state") && url.state == "invalid">
                <p class="error">Email or password is incorrect, please try again or <a href="reset_password.cfm">reset your password</a></p>
            </cfif>
        </form>
        <script>
            document.getElementById("timeZone").value = Intl.DateTimeFormat().resolvedOptions().timeZone;
        </script>
    </body>
</html>
