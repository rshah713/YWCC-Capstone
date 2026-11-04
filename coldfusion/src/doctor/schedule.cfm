<!--- Auth: redirect unsigned-in visitors to sign-in --->
<cfinclude template="../templates/auth_wall.cfm">

<!--- Doctor-only: patients and any other role go to the post-login page --->
<cfscript>
    if (session.role NEQ "doctor") {
        location(url="/" & application.authSuccessRedirect, addToken=false);
    }
</cfscript>

<cfset patientName = "">
<cfset patientId = "">

<cfif structKeyExists(url, "patient_user_id") AND isValid("integer", url.patient_user_id)>
    <cfquery name="patient" datasource="medical_management_app">
        SELECT u.user_id, u.first_name, u.last_name
        FROM dbo.patient p
        INNER JOIN dbo.[user] u ON u.user_id = p.user_id
        WHERE u.user_id = <cfqueryparam value="#url.patient_user_id#" cfsqltype="cf_sql_bigint">
    </cfquery>
    <cfif patient.recordCount>
        <cfset patientName = patient.last_name & ", " & patient.first_name>
        <cfset patientId = patient.user_id>
    </cfif>
</cfif>

<!DOCTYPE html>
<html>
<head>
    <cfinclude template="../templates/sharedHTMLHead.cfm">
    <title>Schedule</title>
</head>
<body>

<cfinclude template="../templates/navbar.cfm">

<cfoutput>
<div class="page-content">
    <h1>Schedule</h1>

    <cfif len(patientName)>
        <p>Placeholder for #encodeForHTML(patientName)# (ID #encodeForHTML(patientId)#) scheduling.</p>
    <cfelse>
        <p>Scheduling is not available yet.</p>
    </cfif>

    <p><a href="/doctor/patient-search.cfm">Back to Patient Search</a></p>
</div>
</cfoutput>

</body>
</html>
