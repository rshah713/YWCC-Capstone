<!--- Must be logged in --->
<cfinclude template="../templates/auth_wall.cfm">

<!--- Must be logged in as a patient --->
<cfif NOT structKeyExists(session, "role") OR session.role NEQ "patient" OR NOT structKeyExists(session, "user_id")>
        <cflocation url="/#application.authSuccessRedirect#" addtoken="false">
</cfif>

<cfset dsn = application.datasourceName>
<cfset patientUserId = session.user_id>

<cfparam name="url.tab" default="active">
<cfif NOT listFindNoCase("active,past", url.tab)><cfset url.tab = "active"></cfif>
<cfset tab = lCase(url.tab)>

<cfparam name="url.prescriptionId" default="">

<!--- Patient name for the heading --->
<cfquery name="patient" datasource="#dsn#">
    SELECT u.first_name, u.last_name
    FROM patient p
    JOIN [user] u ON u.user_id = p.user_id
    WHERE p.user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
</cfquery>

<!--- READ: all of this patient's prescriptions, with the prescriber's name.
      Dates are converted in SQL so ColdFusion gets plain dates instead of datetimeoffset values. --->
<cfquery name="prescriptions" datasource="#dsn#">
    SELECT rx.prescription_id,
           rx.name,
           rx.instructions,
           rx.dosage_amount,
           rx.dosage_unit,
           rx.total_medication_count,
           CAST(rx.start_datetz AS date) AS start_date,
           CAST(rx.end_datetz AS date)   AS end_date,
           -- Compare dates, not times: end dates are saved as midnight UTC, so it stays Active through the end date in the user's time zone
           CASE WHEN CAST(rx.end_datetz AS date) >= <cfqueryparam value="#application.userToday()#" cfsqltype="cf_sql_date"> THEN 'Active' ELSE 'Past' END AS status,
           du.first_name AS doctor_first_name,
           du.last_name  AS doctor_last_name
    FROM prescription rx
    JOIN [user] du ON du.user_id = rx.doctor_user_id
    WHERE rx.patient_user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
    ORDER BY rx.start_datetz DESC
</cfquery>

<!--- Split into Active and Past with query-of-queries --->
<cfquery name="activeRx" dbtype="query">
    SELECT * FROM prescriptions WHERE status = 'Active'
</cfquery>
<cfquery name="pastRx" dbtype="query">
    SELECT * FROM prescriptions WHERE status = 'Past'
</cfquery>
<cfset shownRx = (tab EQ "past") ? pastRx : activeRx>

<!--- Selected prescription for the details section (must belong to this patient) --->
<cfset selected = {}>
<cfif isValid("integer", url.prescriptionId)>
    <cfloop query="prescriptions">
        <cfif prescriptions.prescription_id EQ url.prescriptionId>
            <cfset selected = queryGetRow(prescriptions, prescriptions.currentRow)>
            <cfbreak>
        </cfif>
    </cfloop>
<cfelseif shownRx.recordCount>
    <cfset selected = queryGetRow(shownRx, 1)>
</cfif>

<cfoutput>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <title>My Prescriptions</title>
    <cfinclude template="../templates/sharedHTMLHead.cfm">
</head>
<body>

    <cfinclude template="../templates/navbar.cfm">

    <div class="page">
    <h1>My Prescriptions</h1>
    <p>Review your prescriptions, instructions and medication schedule.</p>

    <cfif NOT patient.recordCount>
        <p>Your patient record could not be found. Please sign out and sign in again.</p>
    <cfelse>
        <p>Patient: #encodeForHTML(patient.first_name & " " & patient.last_name)#</p>

        <p>
            <cfif tab EQ "active">
                <strong>Active (#activeRx.recordCount#)</strong>
            <cfelse>
                <a href="prescriptions.cfm?tab=active">Active (#activeRx.recordCount#)</a>
            </cfif>
            |
            <cfif tab EQ "past">
                <strong>Past (#pastRx.recordCount#)</strong>
            <cfelse>
                <a href="prescriptions.cfm?tab=past">Past (#pastRx.recordCount#)</a>
            </cfif>
        </p>

        <cfif NOT shownRx.recordCount>
            <p>You have no #tab# prescriptions.</p>
        <cfelse>
            <div class="table-scroll">
            <table border="1" cellpadding="6">
                <thead>
                    <tr>
                        <th>Medication</th>
                        <th>Dosage</th>
                        <th>Quantity</th>
                        <th>Prescriber</th>
                        <th>Dates</th>
                        <th>Actions</th>
                    </tr>
                </thead>
                <tbody>
                    <cfloop query="shownRx">
                        <tr>
                            <td>#encodeForHTML(shownRx.name)#</td>
                            <td>#encodeForHTML(shownRx.dosage_amount & " " & shownRx.dosage_unit)#</td>
                            <td>#encodeForHTML(shownRx.total_medication_count)#</td>
                            <td>Dr. #encodeForHTML(shownRx.doctor_first_name & " " & shownRx.doctor_last_name)#</td>
                            <td>#dateFormat(shownRx.start_date, "mmm d, yyyy")# - #dateFormat(shownRx.end_date, "mmm d, yyyy")#</td>
                            <td>
                                <a href="prescriptions.cfm?tab=#tab#&prescriptionId=#shownRx.prescription_id#">View details</a>
                                <cfif tab EQ "active">
                                    | <a href="reminders.cfm?prescriptionId=#shownRx.prescription_id#">Set Reminder</a>
                                </cfif>
                            </td>
                        </tr>
                    </cfloop>
                </tbody>
            </table>
            </div>
        </cfif>

        <cfif NOT structIsEmpty(selected)>
            <h2>Prescription details - #encodeForHTML(selected.name)#</h2>
            <p>
                Prescription ID: #encodeForHTML(selected.prescription_id)#<br>
                Dosage: #encodeForHTML(selected.dosage_amount & " " & selected.dosage_unit)#<br>
                Quantity: #encodeForHTML(selected.total_medication_count)#<br>
                Start date: #dateFormat(selected.start_date, "mmm d, yyyy")#<br>
                End date: #dateFormat(selected.end_date, "mmm d, yyyy")#<br>
                Status: #encodeForHTML(selected.status)#<br>
                Prescriber: Dr. #encodeForHTML(selected.doctor_first_name & " " & selected.doctor_last_name)#
            </p>
            <h3>Instructions</h3>
            <p>#encodeForHTML(selected.instructions)#</p>
            <cfif selected.status EQ "Active">
                <p><a href="reminders.cfm?prescriptionId=#selected.prescription_id#">Set Reminder</a></p>
            </cfif>
        </cfif>
    </cfif>
    </div>

</body>
</html>
</cfoutput>