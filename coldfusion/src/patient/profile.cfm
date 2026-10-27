
<cfset dsn = "medical_management_app">

<cfparam name="url.patientUserId" default="1">
<cfif NOT isValid("integer", url.patientUserId)>
    <cfset url.patientUserId = 1>
</cfif>
<cfset patientUserId = url.patientUserId>

<cfset genderOptions = ["Female", "Male", "Non-binary", "Other", "Prefer not to say"]>
<cfset raceOptions = [
    "American Indian or Alaska Native",
    "Asian",
    "Black or African American",
    "Native Hawaiian or Pacific Islander",
    "White",
    "Two or more races",
    "Other",
    "Prefer not to say"
]>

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
    <cfelseif NOT isDate(dob) OR parseDateTime(dob) GT now()>
        <cfset arrayAppend(errors, "Enter a valid date of birth that is not in the future.")>
    </cfif>
    <cfif NOT arrayFind(genderOptions, gender)><cfset arrayAppend(errors, "Choose a gender option.")></cfif>
    <cfif NOT arrayFind(raceOptions, race)><cfset arrayAppend(errors, "Choose a race option.")></cfif>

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
                <cfset arrayAppend(errors, "No patient was found with ID #patientUserId#, so nothing was saved.")>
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
</head>
<body>

    <header>
        <strong>[Company Title]</strong> - Medication Management System
        <nav>
            <a href="profile.cfm?patientUserId=#patientUserId#"><strong>My Profile</strong></a> |
            <a href="prescriptions.cfm?patientUserId=#patientUserId#">My Prescriptions</a> |
            <a href="reminders.cfm?patientUserId=#patientUserId#">Reminders</a> |
            <a href="##">Calendar / Telehealth</a>
        </nav>
    </header>

    <hr>

    <h1>My Profile</h1>

    <cfif len(successMessage)>
        <p><strong>#encodeForHTML(successMessage)#</strong></p>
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
        <p>No patient was found with ID #encodeForHTML(patientUserId)#.</p>
    <cfelse>
        <form method="post" action="profile.cfm?patientUserId=#patientUserId#">
            <h2>Personal information</h2>
            <p>* Required fields</p>

            <p>
                <label for="firstName">First name *</label><br>
                <input type="text" id="firstName" name="firstName" required
                       value="#encodeForHTMLAttribute(shown.firstName)#">
            </p>

            <p>
                <label for="lastName">Last name *</label><br>
                <input type="text" id="lastName" name="lastName" required
                       value="#encodeForHTMLAttribute(shown.lastName)#">
            </p>

            <p>
                <label for="dateOfBirth">Date of birth *</label><br>
                <input type="date" id="dateOfBirth" name="dateOfBirth" required
                       max="#dateFormat(now(), 'yyyy-mm-dd')#"
                       value="#encodeForHTMLAttribute(shown.dob)#">
                <span id="ageDisplay"></span>
            </p>

            <p>
                <label for="email">Email *</label><br>
                <input type="email" id="email" name="email" required size="40"
                       value="#encodeForHTMLAttribute(shown.email)#">
            </p>

            <p>
                <label for="gender">Gender</label><br>
                <select id="gender" name="gender">
                    <cfloop array="#genderOptions#" item="opt">
                        <option value="#encodeForHTMLAttribute(opt)#" <cfif opt EQ shown.gender>selected</cfif>>#encodeForHTML(opt)#</option>
                    </cfloop>
                </select>
            </p>

            <p>
                <label for="race">Race</label><br>
                <select id="race" name="race">
                    <cfloop array="#raceOptions#" item="opt">
                        <option value="#encodeForHTMLAttribute(opt)#" <cfif opt EQ shown.race>selected</cfif>>#encodeForHTML(opt)#</option>
                    </cfloop>
                </select>
            </p>

            <p>
                <button type="button" id="cancelBtn">Cancel</button>
                <button type="submit">Save Changes</button>
            </p>
        </form>

        <p><small>Last updated: #dateTimeFormat(patient.updated_at, "mmm d, yyyy h:nn tt")#</small></p>
    </cfif>

    <script>
        // Cancel reloads the page so the saved values come back
        document.getElementById("cancelBtn")?.addEventListener("click", function () {
            window.location.href = "profile.cfm?patientUserId=#patientUserId#";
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