<!--- Must be logged in --->
<cfinclude template="../templates/auth_wall.cfm">

<!--- Must be logged in as a patient --->
<cfif NOT structKeyExists(session, "role") OR session.role NEQ "patient" OR NOT structKeyExists(session, "user_id")>
        <cflocation url="/#application.authSuccessRedirect#" addtoken="false">
</cfif>

<cfset dsn = application.datasourceName>
<cfset patientUserId = session.user_id>

<!--- Field limits match the signup form --->
<cfset maxLen = {firstName: 20, lastName: 30, email: 255, gender: 20, race: 25}>

<cfset errors = []>
<cfset successMessage = "">
<cfset isPost = (cgi.request_method EQ "POST")>

<!--- UPDATE: save the submitted form --->
<cfif isPost>
    <cfset firstName = trim(form.firstName ?: "")>
    <cfset lastName  = trim(form.lastName ?: "")>
    <cfset email     = trim(form.email ?: "")>
    <cfset dob       = trim(form.dateOfBirth ?: "")>
    <cfset gender    = trim(form.gender ?: "")>
    <cfset race      = trim(form.race ?: "")>

    <cfif NOT len(firstName)><cfset arrayAppend(errors, "First name is required.")></cfif>
    <cfif NOT len(lastName)><cfset arrayAppend(errors, "Last name is required.")></cfif>
    <cfif NOT len(email)>
        <cfset arrayAppend(errors, "Email is required.")>
    <cfelseif NOT isValid("email", email)>
        <cfset arrayAppend(errors, "Enter a valid email address.")>
    </cfif>
    <cfif NOT len(dob)>
        <cfset arrayAppend(errors, "Date of birth is required.")>
    <cfelseif NOT isDate(dob) OR dateCompare(dob, application.userToday()) GT 0>
        <cfset arrayAppend(errors, "Enter a valid date of birth that is not in the future.")>
    </cfif>
    <cfif NOT len(gender)><cfset arrayAppend(errors, "Gender is required.")></cfif>
    <cfif NOT len(race)><cfset arrayAppend(errors, "Race is required.")></cfif>

    <!--- Keep values within the same limits as the signup form --->
    <cfset submitted = {firstName: firstName, lastName: lastName, email: email, gender: gender, race: race}>
    <cfloop collection="#maxLen#" item="fieldName">
        <cfif len(submitted[fieldName]) GT maxLen[fieldName]>
            <cfset arrayAppend(errors, "#fieldName# must be #maxLen[fieldName]# characters or fewer.")>
        </cfif>
    </cfloop>

    <!--- Email is used to sign in, so it must not belong to another account --->
    <cfif NOT arrayLen(errors)>
        <cfquery name="emailTaken" datasource="#dsn#">
            SELECT TOP (1) user_id
            FROM [user]
            WHERE email = <cfqueryparam value="#email#" cfsqltype="cf_sql_varchar">
              AND user_id <> <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
        </cfquery>
        <cfif emailTaken.recordCount>
            <cfset arrayAppend(errors, "That email is already used by another account.")>
        </cfif>
    </cfif>

    <cfif NOT arrayLen(errors)>
        <cftry>
            <cfquery datasource="#dsn#" result="updateResult">
                UPDATE [user]
                SET first_name    = <cfqueryparam value="#firstName#" cfsqltype="cf_sql_varchar">,
                    last_name     = <cfqueryparam value="#lastName#"  cfsqltype="cf_sql_varchar">,
                    email         = <cfqueryparam value="#email#"     cfsqltype="cf_sql_varchar">,
                    date_of_birth = <cfqueryparam value="#dob#"       cfsqltype="cf_sql_date">,
                    gender        = <cfqueryparam value="#gender#"    cfsqltype="cf_sql_varchar">,
                    race          = <cfqueryparam value="#race#"      cfsqltype="cf_sql_varchar">,
                    updated_at    = SYSDATETIMEOFFSET()
                WHERE user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
                  AND user_id IN (SELECT user_id FROM patient)
            </cfquery>
            <cfif updateResult.recordCount EQ 1>
                <cfset successMessage = "Your information has been saved.">
            <cfelse>
                <cfset arrayAppend(errors, "Your patient record was not found, so nothing was saved.")>
            </cfif>
            <cfcatch type="database">
                <cfset arrayAppend(errors, "The database could not save your changes: #cfcatch.message# #cfcatch.detail#")>
            </cfcatch>
        </cftry>
    </cfif>
</cfif>

<!--- READ: load the patient's current information --->
<cfquery name="patient" datasource="#dsn#">
    SELECT u.user_id, u.first_name, u.last_name, u.email, u.date_of_birth, u.gender, u.race, u.updated_at
    FROM patient p
    JOIN [user] u ON u.user_id = p.user_id
    WHERE p.user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
</cfquery>

<!--- Show what was typed if saving failed, otherwise show what is in the database --->
<cfif isPost AND arrayLen(errors)>
    <cfset shown = {firstName: firstName, lastName: lastName, email: email, dob: dob, gender: gender, race: race}>
<cfelseif patient.recordCount>
    <cfset shown = {
        firstName: patient.first_name,
        lastName:  patient.last_name,
        email:     patient.email,
        dob:       dateFormat(patient.date_of_birth, "yyyy-mm-dd"),
        gender:    patient.gender,
        race:      patient.race
    }>
</cfif>

<cfoutput>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <title>My Profile</title>
    <cfinclude template="../templates/sharedHTMLHead.cfm">
</head>
<body>

    <cfinclude template="../templates/navbar.cfm">

    <div class="page-narrow">
    <h1>My Profile</h1>

    <cfif len(successMessage)>
        <p class="notice"><strong>#encodeForHTML(successMessage)#</strong></p>
    </cfif>

    <cfif arrayLen(errors)>
        <p><strong>Please fix the following:</strong></p>
        <ul>
            <cfloop array="#errors#" item="err">
                <li>#encodeForHTML(err)#</li>
            </cfloop>
        </ul>
    </cfif>

    <cfif NOT patient.recordCount>
        <p>Your patient record could not be found. Please sign out and sign in again.</p>
    <cfelse>
        <form method="post" action="profile.cfm" data-confirm="Save these changes?" data-confirm-ok="Save changes">
            <h2>Personal information</h2>
            <p>* Required fields</p>

            <p>
                <label for="firstName">First name *</label><br>
                <input type="text" id="firstName" name="firstName" data-summary="First name" required maxlength="#maxLen.firstName#"
                       value="#encodeForHTMLAttribute(shown.firstName)#">
            </p>

            <p>
                <label for="lastName">Last name *</label><br>
                <input type="text" id="lastName" name="lastName" data-summary="Last name" required maxlength="#maxLen.lastName#"
                       value="#encodeForHTMLAttribute(shown.lastName)#">
            </p>

            <p>
                <label for="dateOfBirth">Date of birth *</label><br>
                <input type="date" id="dateOfBirth" name="dateOfBirth" data-summary="Date of birth" required
                       max="#application.userToday()#"
                       value="#encodeForHTMLAttribute(shown.dob)#">
                <span id="ageDisplay"></span>
            </p>

            <p>
                <label for="email">Email *</label><br>
                <input type="email" id="email" name="email" data-summary="Email" required maxlength="#maxLen.email#"
                       value="#encodeForHTMLAttribute(shown.email)#">
            </p>

            <p>
                <label for="gender">Gender *</label><br>
                <input type="text" id="gender" name="gender" data-summary="Gender" required maxlength="#maxLen.gender#"
                       value="#encodeForHTMLAttribute(shown.gender)#">
            </p>

            <p>
                <label for="race">Race *</label><br>
                <input type="text" id="race" name="race" data-summary="Race" required maxlength="#maxLen.race#"
                       value="#encodeForHTMLAttribute(shown.race)#">
            </p>

            <p>
                <button type="button" id="cancelBtn">Cancel</button>
                <button type="submit">Save Changes</button>
            </p>
        </form>

        <p><small>Last updated: #application.formatUserDateTime(patient.updated_at, "mmm d, yyyy h:nn tt")#</small></p>
    </cfif>
    </div>

    <script>
        // Cancel reloads the page so the saved values come back
        document.getElementById("cancelBtn")?.addEventListener("click", function () {
            window.location.href = "profile.cfm";
        });

        // Show the age calculated from the date of birth (age is not stored in the database)
        function showAge() {
            var input = document.getElementById("dateOfBirth");
            var out = document.getElementById("ageDisplay");
            if (!input || !out) return;
            if (!input.value) { out.textContent = ""; return; }
            var dob = new Date(input.value + "T00:00:00");
            var today = new Date();
            var age = today.getFullYear() - dob.getFullYear();
            var m = today.getMonth() - dob.getMonth();
            if (m < 0 || (m === 0 && today.getDate() < dob.getDate())) age--;
            out.textContent = age >= 0 ? "Age: " + age : "";
        }
        document.getElementById("dateOfBirth")?.addEventListener("input", showAge);
        showAge();
    </script>

</body>
</html>
</cfoutput>