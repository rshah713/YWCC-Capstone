<cfscript>
// Signup has two requests: check credentials, then cond. create a new user's profile and role row.
responseBody = {};
shouldIssueToken = false;
userId = 0;

if (cgi.request_method == "POST") {
    phase = structKeyExists(form, "phase") ? form.phase : "";
    accountType = structKeyExists(form, "state") ? form.state : "";

    if (accountType == "doctor" || accountType == "patient") {
        email = form.email;
        password = form.password;

        userLookup = queryExecute(
            "SELECT TOP (1) user_id, hashed_password FROM [user] WHERE email = :email",
            {
                email: { value: email, cfsqltype: "cf_sql_varchar" }
            },
            { datasource: application.datasourceName }
        );

        if (phase == "check" && userLookup.recordCount == 0) {
            responseBody = { needsProfile: true };
        } else if (phase == "check") {
            
            // Existing accounts need password check before a role is linked or a token is issued.
            userId = userLookup.user_id[1];
            passwordMatches = false;
            try {
                passwordMatches = passwordHashVerify(password, userLookup.hashed_password[1]);
            } catch (any error) {
                passwordMatches = false;
            }

            if (passwordMatches) {
                requestedRole = queryExecute(
                    "SELECT TOP (1) user_id FROM " & accountType & " WHERE user_id = :user_id",
                    { user_id: { value: userId, cfsqltype: "cf_sql_bigint" } },
                    { datasource: application.datasourceName }
                );

                if (requestedRole.recordCount == 0) {
                    queryExecute(
                        "INSERT INTO " & accountType & " (user_id) VALUES (:user_id)",
                        { user_id: { value: userId, cfsqltype: "cf_sql_bigint" } },
                        { datasource: application.datasourceName }
                    );
                }
                shouldIssueToken = true;
                responseBody = { redirect: application.authSuccessRedirect };
            } else {
                responseBody = { error: "Email or password is incorrect." };
            }
        } else {
            firstName = form.fname;
            lastName = form.lname;
            dateOfBirth = form.date_of_birth;
            gender =  form.gender;
            race = form.race;
            hashedPassword = passwordHashGenerate(password);

            try {
                transaction {
                    insertedUser = queryExecute(
                        "
                            INSERT INTO [user]
                                (email, hashed_password, first_name, last_name,
                                 date_of_birth, gender, race)
                            OUTPUT INSERTED.user_id AS user_id
                            VALUES
                                (:email, :hashed_password, :first_name, :last_name,
                                 :date_of_birth, :gender, :race)
                        ",
                        {
                            email: { value: email, cfsqltype: "cf_sql_varchar" },
                            hashed_password: { value: hashedPassword, cfsqltype: "cf_sql_varchar" },
                            first_name: { value: firstName, cfsqltype: "cf_sql_varchar" },
                            last_name: { value: lastName, cfsqltype: "cf_sql_varchar" },
                            date_of_birth: { value: dateOfBirth, cfsqltype: "cf_sql_date" },
                            gender: { value: gender, cfsqltype: "cf_sql_varchar" },
                            race: { value: race, cfsqltype: "cf_sql_varchar" }
                        },
                        { datasource: application.datasourceName }
                    );
                    userId = insertedUser.user_id[1];
                    queryExecute(
                        "INSERT INTO " & accountType & " (user_id) VALUES (:user_id)",
                        { user_id: { value: userId, cfsqltype: "cf_sql_bigint" } },
                        { datasource: application.datasourceName }
                    );
                }
                shouldIssueToken = true;
                responseBody = { redirect: application.authSuccessRedirect };
            } catch (any error) {
                responseBody = { error: "We couldn't create the account. Please try again." };
            }
        }

        if (shouldIssueToken) {
            structClear(session);
            session.timeZone = form.timeZone;
            session.role = accountType; //session expires with defn' in @Application.cfc
            session.user_id = userId;
        }
    }
}

cfcontent(type="application/json; charset=utf-8", reset=true);
writeOutput(serializeJSON(responseBody));
</cfscript>
